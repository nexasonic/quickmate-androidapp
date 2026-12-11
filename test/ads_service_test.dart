import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quickmate/core/storage_service.dart';
import 'package:quickmate/models/user_model.dart';
import 'package:quickmate/services/ads_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeLoadedInterstitialHandle implements LoadedInterstitialHandle {
  VoidCallback? _onDismissed;
  void Function(String)? _onFailedToShow;

  bool failOnShow = false;
  bool wasShown = false;
  bool wasDisposed = false;

  @override
  void setCallbacks({
    required VoidCallback onDismissed,
    required void Function(String errorMessage) onFailedToShow,
  }) {
    _onDismissed = onDismissed;
    _onFailedToShow = onFailedToShow;
  }

  @override
  Future<void> show() async {
    wasShown = true;
    if (failOnShow) {
      _onFailedToShow?.call('3: simulated show failure');
    } else {
      _onDismissed?.call();
    }
  }

  @override
  Future<void> dispose() async {
    wasDisposed = true;
  }
}

class _FakeAdsSdkClient implements AdsSdkClient {
  int initializeCalls = 0;
  final List<String> loadedUnitIds = [];
  final List<_FakeLoadedInterstitialHandle> createdHandles = [];
  bool nextAdFailsToShow = false;

  @override
  Future<void> initialize() async {
    initializeCalls++;
  }

  @override
  Future<void> loadInterstitial({
    required String adUnitId,
    required void Function(LoadedInterstitialHandle ad) onLoaded,
    required void Function(String errorMessage) onFailed,
  }) async {
    loadedUnitIds.add(adUnitId);
    final handle = _FakeLoadedInterstitialHandle()..failOnShow = nextAdFailsToShow;
    nextAdFailsToShow = false;
    createdHandles.add(handle);
    onLoaded(handle);
  }
}

void main() {
  late int fakeNowMs;
  late _FakeAdsSdkClient fakeSdk;

  Future<void> setupHarness({
    Map<String, Object> initialPrefs = const {},
    int startMs = 1_700_000_000_000,
    bool isReleaseMode = false,
  }) async {
    SharedPreferences.setMockInitialValues(initialPrefs);
    await StorageService.resetForTest();
    fakeNowMs = startMs;
    fakeSdk = _FakeAdsSdkClient();
    await AdsService.configureForTest(
      sdkClient: fakeSdk,
      nowMsProvider: () => fakeNowMs,
      isAndroidPlatform: true,
      isReleaseMode: isReleaseMode,
    );
  }

  tearDown(() async {
    await AdsService.resetForTest();
  });

  test('uses official AdMob test ID in debug and live QuickMate unit ID in release', () {
    expect(
      AdsService.resolveInterstitialAdUnitId(
        isAndroidOverride: true,
        releaseModeOverride: false,
      ),
      AdsService.testAndroidInterstitialUnitId,
    );
    expect(
      AdsService.resolveInterstitialAdUnitId(
        isAndroidOverride: true,
        releaseModeOverride: true,
      ),
      AdsService.liveAndroidInterstitialUnitId,
    );
    expect(AdsService.androidAppId, 'ca-app-pub-5431628155552217~1163653139');
  });

  test('enforces subscription 10-minute cooldown across navigation and persists across restarts', () async {
    await setupHarness();
    await AdsService.init();

    // Logged-in user on plan with ads every 10 minutes
    await AdsService.syncFromUser(
      UserModel.fromJson({
        'id': 1,
        'name': 'Starter User',
        'email': 'starter@example.com',
        'active_subscription': {
          'plan_id': 1,
          'title': 'Free Basic Plan',
          'ads_enabled': true,
          'ads_interval_minutes': 10,
          'ads_label': 'Ads every 10 mins',
        },
      }),
    );

    await pumpEventQueue();
    expect(AdsService.adsEnabled, isTrue);
    expect(AdsService.intervalMinutes, 10);
    expect(AdsService.hasLoadedAd, isTrue);
    expect(fakeSdk.initializeCalls, 1);

    // Immediately after launch (< 10 min) -> must NOT show
    expect(await AdsService.maybeShowInterstitial(placement: 'home_card_detail'), isFalse);
    expect(AdsService.shownCountForTest, 0);

    // 9m59s elapsed -> still within cooldown
    fakeNowMs += (9 * 60 + 59) * 1000;
    expect(await AdsService.maybeShowInterstitial(placement: 'bottom_tab_1'), isFalse);
    expect(AdsService.shownCountForTest, 0);

    // 10m00s elapsed -> shows first interstitial and preloads next one
    fakeNowMs += 1000;
    expect(await AdsService.maybeShowInterstitial(placement: 'discover_card_detail'), isTrue);
    await pumpEventQueue();
    expect(AdsService.shownCountForTest, 1);
    expect(fakeSdk.createdHandles.first.wasShown, isTrue);
    expect(fakeSdk.createdHandles.first.wasDisposed, isTrue);
    expect(AdsService.hasLoadedAd, isTrue);

    // Simulate closing and reopening the app 5 minutes later (keeping SharedPreferences)
    final savedPrefs = await SharedPreferences.getInstance();
    final persistedTimestamp = savedPrefs.getInt('ads_last_shown_at_ms');
    final persistedConfig = savedPrefs.getString('ads_effective_config');
    expect(persistedTimestamp, fakeNowMs);
    expect(persistedConfig, isNotNull);

    fakeNowMs += 5 * 60 * 1000; // 5 mins since first ad
    await AdsService.configureForTest(
      sdkClient: fakeSdk,
      nowMsProvider: () => fakeNowMs,
      isAndroidPlatform: true,
      isReleaseMode: false,
    );
    await AdsService.init();
    await pumpEventQueue();

    // Still only 5 mins elapsed after restart -> must NOT show
    expect(await AdsService.maybeShowInterstitial(placement: 'app_resume'), isFalse);

    // +5 more mins (= 10 mins total after first ad) -> shows second ad
    fakeNowMs += 5 * 60 * 1000;
    expect(await AdsService.maybeShowInterstitial(placement: 'map_card_detail'), isTrue);
    expect(AdsService.shownCountForTest, 1);
  });

  test('disposes preloaded ad immediately and stops showing when switched to Ad-Free plan', () async {
    await setupHarness();
    await AdsService.init();

    await AdsService.applyConfig(adsEnabled: true, adsIntervalMinutes: 10);
    await pumpEventQueue();
    expect(AdsService.hasLoadedAd, isTrue);
    final preloaded = fakeSdk.createdHandles.first;

    // Upgrade to Ad-Free plan
    await AdsService.syncFromApiPayload({
      'active_subscription': {
        'plan_id': 2,
        'title': 'Pro Ad-Free',
        'ads_enabled': false,
        'ads_interval_minutes': 0,
        'ads_label': 'Ad-free',
      },
    });

    expect(AdsService.adsEnabled, isFalse);
    expect(AdsService.hasLoadedAd, isFalse);
    expect(preloaded.wasDisposed, isTrue);

    fakeNowMs += 60 * 60 * 1000; // 1 hour later
    expect(await AdsService.maybeShowInterstitial(placement: 'home_card_detail'), isFalse);
    expect(AdsService.shownCountForTest, 0);
  });

  test('guest users follow admin ads_config from /home and stop when admin disables guest ads', () async {
    await setupHarness();
    await AdsService.init();

    // Guest /home payload (15 min interval from admin coin_preferences)
    await AdsService.syncFromApiPayload({
      'active_subscription': null,
      'ads_config': {
        'ads_enabled': true,
        'ads_interval_minutes': 15,
        'ads_label': 'Ads every 15 mins',
        'source': 'guest_preferences',
      },
    });
    await pumpEventQueue();
    expect(AdsService.adsEnabled, isTrue);
    expect(AdsService.intervalMinutes, 15);

    fakeNowMs += 14 * 60 * 1000;
    expect(await AdsService.maybeShowInterstitial(placement: 'home_card_detail'), isFalse);

    fakeNowMs += 60 * 1000;
    expect(await AdsService.maybeShowInterstitial(placement: 'home_card_detail'), isTrue);
    await pumpEventQueue();
    expect(AdsService.shownCountForTest, 1);

    // Admin disables guest ads in backend preferences -> next /home refresh disables ads
    await AdsService.syncFromApiPayload({
      'active_subscription': null,
      'ads_config': {
        'ads_enabled': false,
        'ads_interval_minutes': 0,
        'ads_label': 'Ad-free',
        'source': 'guest_preferences',
      },
    });

    fakeNowMs += 30 * 60 * 1000;
    expect(AdsService.adsEnabled, isFalse);
    expect(await AdsService.maybeShowInterstitial(placement: 'bottom_tab_3'), isFalse);
  });

  test('failed ad show restores prior cooldown so next eligible navigation retries cleanly', () async {
    await setupHarness();
    await AdsService.init();
    fakeSdk.nextAdFailsToShow = true;

    await AdsService.applyConfig(adsEnabled: true, adsIntervalMinutes: 10);
    await pumpEventQueue();

    fakeNowMs += 10 * 60 * 1000;
    expect(await AdsService.maybeShowInterstitial(placement: 'home_card_detail'), isFalse);
    await pumpEventQueue();

    // Cooldown remains elapsed, and replacement ad preloaded -> next navigation shows cleanly
    expect(AdsService.hasLoadedAd, isTrue);
    expect(await AdsService.maybeShowInterstitial(placement: 'discover_card_detail'), isTrue);
    expect(AdsService.shownCountForTest, 1);
  });
}
