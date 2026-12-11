import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../core/storage_service.dart';
import '../models/subscription_models.dart';
import '../models/user_model.dart';

/// Abstraction around the full-screen interstitial handle so [AdsService] can
/// be unit-tested without native platform channels.
abstract class LoadedInterstitialHandle {
  void setCallbacks({
    required VoidCallback onDismissed,
    required void Function(String errorMessage) onFailedToShow,
  });

  Future<void> show();

  Future<void> dispose();
}

/// Abstraction around Google Mobile Ads SDK initialization and loading.
abstract class AdsSdkClient {
  Future<void> initialize();

  Future<void> loadInterstitial({
    required String adUnitId,
    required void Function(LoadedInterstitialHandle ad) onLoaded,
    required void Function(String errorMessage) onFailed,
  });
}

class _GoogleLoadedInterstitialHandle implements LoadedInterstitialHandle {
  _GoogleLoadedInterstitialHandle(this._ad);

  final InterstitialAd _ad;

  @override
  void setCallbacks({
    required VoidCallback onDismissed,
    required void Function(String errorMessage) onFailedToShow,
  }) {
    _ad.fullScreenContentCallback = FullScreenContentCallback<InterstitialAd>(
      onAdDismissedFullScreenContent: (ad) {
        onDismissed();
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        onFailedToShow('${error.code}: ${error.message}');
      },
    );
  }

  @override
  Future<void> show() => _ad.show();

  @override
  Future<void> dispose() => _ad.dispose();
}

class _GoogleMobileAdsClient implements AdsSdkClient {
  @override
  Future<void> initialize() async {
    await MobileAds.instance.initialize();
  }

  @override
  Future<void> loadInterstitial({
    required String adUnitId,
    required void Function(LoadedInterstitialHandle ad) onLoaded,
    required void Function(String errorMessage) onFailed,
  }) async {
    await InterstitialAd.load(
      adUnitId: adUnitId,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (InterstitialAd ad) {
          onLoaded(_GoogleLoadedInterstitialHandle(ad));
        },
        onAdFailedToLoad: (LoadAdError error) {
          onFailed('${error.code}: ${error.message}');
        },
      ),
    );
  }
}

/// Policy-safe Google AdMob interstitial manager that enforces backend-driven
/// subscription rules and guest preferences with a persistent interval cooldown.
class AdsService {
  AdsService._();

  /// Production QuickMate Android App ID (also declared in AndroidManifest.xml).
  static const String androidAppId = 'ca-app-pub-5431628155552217~1163653139';

  /// Production QuickMate Android Interstitial Ad Unit ID.
  static const String liveAndroidInterstitialUnitId =
      'ca-app-pub-5431628155552217/4004217700';

  /// Official Google AdMob Android Interstitial test unit ID used in debug/profile.
  static const String testAndroidInterstitialUnitId =
      'ca-app-pub-3940256099942544/1033173712';

  /// Optional build-time override: `--dart-define=USE_LIVE_ADS=true`.
  static const bool useLiveAdsOverride = bool.fromEnvironment(
    'USE_LIVE_ADS',
    defaultValue: false,
  );

  static const int _maxRetryAttempts = 4;

  static AdsSdkClient _sdkClient = _GoogleMobileAdsClient();
  static int Function() _nowMsProvider =
      () => DateTime.now().millisecondsSinceEpoch;
  static bool? _platformOverride;
  static bool? _releaseModeOverride;

  static bool _initialized = false;
  static Future<void>? _sdkInitFuture;
  static bool _adsEnabled = false;
  static int _intervalMinutes = 0;

  static LoadedInterstitialHandle? _loadedAd;
  static bool _isLoadingAd = false;
  static bool _isShowingAd = false;
  static int _loadRetryCount = 0;
  static Timer? _retryTimer;
  static int _shownCountForTest = 0;

  static bool get isSupportedPlatform {
    if (_platformOverride != null) return _platformOverride!;
    if (kIsWeb) return false;
    return Platform.isAndroid;
  }

  static bool get adsEnabled => _adsEnabled && _intervalMinutes >= 1;

  static int get intervalMinutes => _intervalMinutes;

  @visibleForTesting
  static bool get hasLoadedAd => _loadedAd != null;

  @visibleForTesting
  static int get shownCountForTest => _shownCountForTest;

  /// Resolve active AdMob Interstitial Ad Unit ID based on build mode and platform.
  static String resolveInterstitialAdUnitId({
    bool? isAndroidOverride,
    bool? releaseModeOverride,
  }) {
    final isAndroid = isAndroidOverride ?? (!kIsWeb && Platform.isAndroid);
    final useLive = (releaseModeOverride ?? kReleaseMode) || useLiveAdsOverride;
    if (isAndroid && useLive) {
      return liveAndroidInterstitialUnitId;
    }
    return testAndroidInterstitialUnitId;
  }

  /// Hydrate cached ad policy from local storage without blocking startup and
  /// kick off SDK initialization in the background.
  static Future<void> init() async {
    await StorageService.init();
    _loadCachedConfigIntoMemory();
    _initialized = true;

    if (!isSupportedPlatform) return;
    unawaited(_ensureSdkInitialized());
    if (adsEnabled) {
      unawaited(_preloadInterstitial());
    }
  }

  static void _loadCachedConfigIntoMemory() {
    final cachedAds = StorageService.getAdsConfig();
    if (cachedAds != null) {
      final enabled = _parseBool(cachedAds['ads_enabled']);
      final interval = _parseInt(cachedAds['ads_interval_minutes']);
      _setMemoryConfig(adsEnabled: enabled, adsIntervalMinutes: interval);
      return;
    }

    final storedUserMap = StorageService.getUser();
    if (storedUserMap != null) {
      final user = UserModel.fromJson(storedUserMap);
      _setMemoryConfig(
        adsEnabled: user.adsEnabled,
        adsIntervalMinutes: user.adsIntervalMinutes,
      );
    }
  }

  static Future<void> _ensureSdkInitialized() async {
    if (!isSupportedPlatform) return;
    _sdkInitFuture ??= _sdkClient.initialize().catchError((Object err) {
      debugPrint('[AdsService] MobileAds.initialize failed: $err');
    });
    await _sdkInitFuture;
  }

  /// Apply an updated ad rule (from `/home`, `/profile`, `/auth`, or `/subscriptions`).
  static Future<void> applyConfig({
    required bool adsEnabled,
    required int adsIntervalMinutes,
  }) async {
    await StorageService.init();
    final effectiveEnabled = adsEnabled && adsIntervalMinutes >= 1;
    final effectiveInterval = effectiveEnabled ? adsIntervalMinutes : 0;

    _setMemoryConfig(
      adsEnabled: effectiveEnabled,
      adsIntervalMinutes: effectiveInterval,
    );

    await StorageService.saveAdsConfig(
      adsEnabled: effectiveEnabled,
      adsIntervalMinutes: effectiveInterval,
    );

    if (!effectiveEnabled) {
      await _disposePendingAd();
      return;
    }

    if (StorageService.getLastAdShownAtMs() == null) {
      await StorageService.saveLastAdShownAtMs(_nowMsProvider());
    }

    if (_initialized && isSupportedPlatform) {
      unawaited(_preloadInterstitial());
    }
  }

  static void _setMemoryConfig({
    required bool adsEnabled,
    required int adsIntervalMinutes,
  }) {
    final effectiveEnabled = adsEnabled && adsIntervalMinutes >= 1;
    _adsEnabled = effectiveEnabled;
    _intervalMinutes = effectiveEnabled ? adsIntervalMinutes : 0;
  }

  /// Sync ad policy from an authenticated [UserModel].
  static Future<void> syncFromUser(UserModel? user) async {
    if (user == null) {
      return;
    }
    await applyConfig(
      adsEnabled: user.adsEnabled,
      adsIntervalMinutes: user.adsIntervalMinutes,
    );
  }

  /// Sync ad policy from any API `data` map containing `ads_config` and/or
  /// `active_subscription`.
  static Future<void> syncFromApiPayload(Map<String, dynamic>? payload) async {
    if (payload == null) return;

    final rawAdsConfig = payload['ads_config'];
    if (rawAdsConfig is Map<String, dynamic>) {
      await applyConfig(
        adsEnabled: _parseBool(rawAdsConfig['ads_enabled']),
        adsIntervalMinutes: _parseInt(rawAdsConfig['ads_interval_minutes']),
      );
      return;
    }

    final rawActiveSub = payload['active_subscription'];
    if (rawActiveSub is Map<String, dynamic>) {
      final info = ActiveSubscriptionInfo.fromJson(rawActiveSub);
      await applyConfig(
        adsEnabled: info.adsEnabled,
        adsIntervalMinutes: info.adsIntervalMinutes,
      );
    }
  }

  /// Reset in-memory user-scoped ad state upon logout so the subsequent guest
  /// `/home` sync establishes guest rules cleanly.
  static Future<void> resetForGuestTransition() async {
    await _disposePendingAd();
    _setMemoryConfig(adsEnabled: false, adsIntervalMinutes: 0);
  }

  /// Check whether the persisted interval cooldown has elapsed and an ad may be shown.
  static bool isCooldownElapsed({int? nowMs}) {
    if (!adsEnabled) return false;
    final lastShownMs = StorageService.getLastAdShownAtMs();
    if (lastShownMs == null) return false;

    final currentMs = nowMs ?? _nowMsProvider();
    final requiredGapMs = _intervalMinutes * Duration.millisecondsPerMinute;
    return (currentMs - lastShownMs) >= requiredGapMs;
  }

  /// Attempt to show an interstitial ad at a natural navigation transition.
  ///
  /// Returns `true` if an ad was displayed and dismissed, or `false` immediately
  /// (with zero UI delay) if ads are disabled, the cooldown has not elapsed,
  /// an ad is already showing, or no preloaded creative is ready yet.
  static Future<bool> maybeShowInterstitial({
    required String placement,
  }) async {
    if (!_initialized || !isSupportedPlatform || !adsEnabled || _isShowingAd) {
      return false;
    }

    if (StorageService.getLastAdShownAtMs() == null) {
      await StorageService.saveLastAdShownAtMs(_nowMsProvider());
      unawaited(_preloadInterstitial());
      return false;
    }

    if (!isCooldownElapsed()) {
      unawaited(_preloadInterstitial());
      return false;
    }

    final ad = _loadedAd;
    if (ad == null) {
      unawaited(_preloadInterstitial());
      return false;
    }

    _loadedAd = null;
    _isShowingAd = true;
    final completer = Completer<bool>();
    final previousLastShownMs = StorageService.getLastAdShownAtMs();

    // Record cooldown start immediately when show begins so closing/killing the
    // app mid-ad cannot bypass the frequency interval.
    await StorageService.saveLastAdShownAtMs(_nowMsProvider());

    Future<void> restorePreviousCooldown() async {
      if (previousLastShownMs != null) {
        await StorageService.saveLastAdShownAtMs(previousLastShownMs);
      }
    }

    void completeOnce(bool shown) {
      if (!completer.isCompleted) {
        completer.complete(shown);
      }
    }

    ad.setCallbacks(
      onDismissed: () async {
        _isShowingAd = false;
        _shownCountForTest++;
        await StorageService.saveLastAdShownAtMs(_nowMsProvider());
        await ad.dispose();
        completeOnce(true);
        if (adsEnabled) {
          unawaited(_preloadInterstitial());
        }
      },
      onFailedToShow: (errorMessage) async {
        debugPrint('[AdsService] Interstitial failed to show ($placement): $errorMessage');
        _isShowingAd = false;
        await restorePreviousCooldown();
        await ad.dispose();
        completeOnce(false);
        if (adsEnabled) {
          unawaited(_preloadInterstitial());
        }
      },
    );

    try {
      await ad.show();
    } catch (e) {
      debugPrint('[AdsService] Interstitial show() exception ($placement): $e');
      _isShowingAd = false;
      await restorePreviousCooldown();
      await ad.dispose();
      completeOnce(false);
      if (adsEnabled) {
        unawaited(_preloadInterstitial());
      }
    }

    return completer.future;
  }

  static Future<void> _preloadInterstitial() async {
    if (!isSupportedPlatform || !adsEnabled || _isLoadingAd || _loadedAd != null) {
      return;
    }

    await _ensureSdkInitialized();
    if (!adsEnabled || _isLoadingAd || _loadedAd != null) return;

    _isLoadingAd = true;
    final unitId = resolveInterstitialAdUnitId(
      isAndroidOverride: _platformOverride,
      releaseModeOverride: _releaseModeOverride,
    );

    try {
      await _sdkClient.loadInterstitial(
        adUnitId: unitId,
        onLoaded: (LoadedInterstitialHandle ad) {
          _isLoadingAd = false;
          _loadRetryCount = 0;
          if (!adsEnabled) {
            unawaited(ad.dispose());
            return;
          }
          _loadedAd = ad;
        },
        onFailed: (String errorMessage) {
          _isLoadingAd = false;
          debugPrint('[AdsService] Interstitial failed to load ($unitId): $errorMessage');
          _scheduleRetryPreload();
        },
      );
    } catch (e) {
      _isLoadingAd = false;
      debugPrint('[AdsService] Interstitial load() exception: $e');
      _scheduleRetryPreload();
    }
  }

  static void _scheduleRetryPreload() {
    if (!adsEnabled || _loadRetryCount >= _maxRetryAttempts) return;
    _retryTimer?.cancel();
    final delaySeconds = 1 << (_loadRetryCount + 1); // 2s, 4s, 8s, 16s
    _loadRetryCount++;
    _retryTimer = Timer(Duration(seconds: delaySeconds), () {
      if (adsEnabled) {
        unawaited(_preloadInterstitial());
      }
    });
  }

  static Future<void> _disposePendingAd() async {
    _retryTimer?.cancel();
    _retryTimer = null;
    _loadRetryCount = 0;
    _isLoadingAd = false;
    final pending = _loadedAd;
    _loadedAd = null;
    if (pending != null) {
      try {
        await pending.dispose();
      } catch (_) {}
    }
  }

  static bool _parseBool(dynamic value) {
    if (value is bool) return value;
    if (value is num) return value != 0;
    if (value is String) {
      final v = value.toLowerCase().trim();
      return v == '1' || v == 'true' || v == 'yes';
    }
    return false;
  }

  static int _parseInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  /// Configure fake/mock dependencies for automated unit and widget tests.
  @visibleForTesting
  static Future<void> configureForTest({
    AdsSdkClient? sdkClient,
    int Function()? nowMsProvider,
    bool isAndroidPlatform = true,
    bool isReleaseMode = false,
  }) async {
    await resetForTest();
    if (sdkClient != null) {
      _sdkClient = sdkClient;
    }
    if (nowMsProvider != null) {
      _nowMsProvider = nowMsProvider;
    }
    _platformOverride = isAndroidPlatform;
    _releaseModeOverride = isReleaseMode;
  }

  @visibleForTesting
  static Future<void> resetForTest() async {
    await _disposePendingAd();
    _sdkClient = _GoogleMobileAdsClient();
    _nowMsProvider = () => DateTime.now().millisecondsSinceEpoch;
    _platformOverride = null;
    _releaseModeOverride = null;
    _initialized = false;
    _sdkInitFuture = null;
    _adsEnabled = false;
    _intervalMinutes = 0;
    _isShowingAd = false;
    _shownCountForTest = 0;
  }
}
