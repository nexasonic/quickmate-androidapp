import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:quickmate/core/app_theme.dart';
import 'package:quickmate/core/storage_service.dart';
import 'package:quickmate/profile_screen.dart';
import 'package:quickmate/screens/coins_screen.dart';
import 'package:quickmate/screens/refer_earn_screen.dart';
import 'package:quickmate/services/referral_service.dart';
import 'package:quickmate/signup_screen.dart';

class _CoinsMockState {
  String? referralCode;
  int coinsBalance = 120;
  int coinsEarned = 150;
  int coinsRedeemed = 30;
}

class _CoinsMockHttpOverrides extends HttpOverrides {
  final _CoinsMockState state;
  _CoinsMockHttpOverrides(this.state);

  @override
  HttpClient createHttpClient(SecurityContext? context) => _MockHttpClient(state);
}

class _MockHttpClient implements HttpClient {
  final _CoinsMockState state;
  _MockHttpClient(this.state);

  @override
  bool autoUncompress = true;

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async {
    return _MockHttpClientRequest(method, url, state);
  }

  @override
  Future<HttpClientRequest> getUrl(Uri url) => openUrl('GET', url);

  @override
  void close({bool force = false}) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _MockHttpClientRequest implements HttpClientRequest {
  @override
  final String method;
  final Uri url;
  final _CoinsMockState state;
  final Completer<HttpClientResponse> _done = Completer<HttpClientResponse>();
  final _MockHttpHeaders _headers = _MockHttpHeaders();

  _MockHttpClientRequest(this.method, this.url, this.state);

  @override
  HttpHeaders get headers => _headers;

  @override
  Encoding get encoding => utf8;

  @override
  set encoding(Encoding value) {}

  @override
  bool bufferOutput = true;

  @override
  int contentLength = -1;

  @override
  bool followRedirects = true;

  @override
  int maxRedirects = 5;

  @override
  bool persistentConnection = true;

  @override
  Uri get uri => url;

  @override
  void add(List<int> data) {}

  @override
  Future<void> addStream(Stream<List<int>> stream) async {
    await stream.drain<void>();
  }

  @override
  void write(Object? object) {}

  @override
  Future<HttpClientResponse> close() {
    final path = url.path;
    Map<String, dynamic> payload;

    if (path.endsWith('/user/profile')) {
      payload = {
        'success': true,
        'data': {
          'id': 42,
          'name': 'Alex',
          'email': 'alex@gmail.com',
          'coins_balance': state.coinsBalance,
          'coins_earned': state.coinsEarned,
          'coins_redeemed': state.coinsRedeemed,
          'referral_code': state.referralCode,
          'profile': {'show_location': true},
        },
      };
    } else if (path.endsWith('/coins/summary')) {
      payload = {
        'success': true,
        'data': {
          'coins_balance': state.coinsBalance,
          'coins_earned': state.coinsEarned,
          'coins_redeemed': state.coinsRedeemed,
          'purchased_count': 1,
          'rules': {
            'live_work_reward_coins': 1,
            'live_work_cooldown_hours': 24,
            'other_card_reward_coins': 2,
            'other_card_cooldown_days': 30,
            'business_card_reward_coins': 5,
            'business_card_cooldown_days': 365,
            'verification_reward_coins': 10,
            'referral_first_card_reward_coins': 5,
            'referral_verified_reward_coins': 20,
          },
          'transactions': [
            {
              'id': 1,
              'direction': 'credit',
              'is_credit': true,
              'amount': 10,
              'balance_after': 120,
              'action_type': 'user_verified',
              'action_label': 'KYC Verification Bonus',
              'description': 'KYC Profile Verification Bonus',
              'created_at_human': '1 hour ago',
            },
          ],
        },
      };
    } else if (path.endsWith('/coins/gift-cards')) {
      payload = {
        'success': true,
        'data': [
          {
            'id': 10,
            'title': 'BookMyShow ₹100 Voucher',
            'brand_name': 'BookMyShow',
            'description': 'Movie ticket discount',
            'terms_conditions': 'Valid on 2+ tickets.',
            'image_url': null,
            'coins_required': 100,
            'is_available': true,
          },
          {
            'id': 11,
            'title': 'Out of Stock Card',
            'brand_name': 'TestBrand',
            'description': 'Should be filtered out',
            'terms_conditions': 'None',
            'image_url': null,
            'coins_required': 50,
            'available_coupons_count': 0,
          },
          {
            'id': 12,
            'title': 'Zero Flag Card',
            'brand_name': 'TestBrand',
            'description': 'Also hidden',
            'terms_conditions': 'None',
            'image_url': null,
            'coins_required': 50,
            'is_available': false,
          },
        ],
      };
    } else if (path.endsWith('/coins/purchased-cards')) {
      payload = {
        'success': true,
        'data': [
          {
            'id': 99,
            'code': 'AMZ-XYZ-777',
            'coins_spent': 30,
            'redeemed_at_human': 'Yesterday',
            'gift_card': {
              'id': 5,
              'title': 'Amazon ₹50 Gift Card',
              'brand_name': 'Amazon',
              'description': 'Shopping voucher',
              'terms_conditions': 'Valid 12 months.',
              'image_url': null,
            },
          },
        ],
      };
    } else if (path.endsWith('/referrals/generate-code')) {
      state.referralCode = 'QM9K4P2X';
      payload = {
        'success': true,
        'message': 'Referral code created successfully.',
        'data': {
          'referral_code': 'QM9K4P2X',
          'referral_link': 'https://quickmate.nexasonic.com/register?ref=QM9K4P2X',
        },
      };
    } else if (path.endsWith('/referrals')) {
      payload = {
        'success': true,
        'data': {
          'referral_code': state.referralCode,
          'referral_link': state.referralCode != null
              ? 'https://quickmate.nexasonic.com/register?ref=${state.referralCode}'
              : null,
          'rules': {
            'verification_reward_coins': 10,
            'referral_first_card_reward_coins': 5,
            'referral_verified_reward_coins': 20,
          },
          'stats': {
            'total_invited': 1,
            'first_card_count': 1,
            'verified_count': 0,
            'total_coins_earned': 5,
          },
          'referrals': [
            {
              'id': 1,
              'referred_user_name': 'Sam',
              'joined_at_human': '2 days ago',
              'first_card_rewarded': true,
              'first_card_coins_awarded': 5,
              'verified_rewarded': false,
              'verified_coins_awarded': 0,
              'total_coins': 5,
            },
          ],
        },
      };
    } else {
      payload = {'success': true, 'data': {}};
    }

    final bytes = utf8.encode(jsonEncode(payload));
    final resp = _MockHttpClientResponse(200, bytes);
    _done.complete(resp);
    return Future.value(resp);
  }

  @override
  Future<HttpClientResponse> get done => _done.future;

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _MockHttpHeaders implements HttpHeaders {
  @override
  ContentType? get contentType => ContentType.json;

  @override
  String? value(String name) {
    if (name.toLowerCase() == HttpHeaders.contentTypeHeader) {
      return 'application/json; charset=utf-8';
    }
    return null;
  }

  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {}

  @override
  void add(String name, Object value, {bool preserveHeaderCase = false}) {}

  @override
  void forEach(void Function(String name, List<String> values) action) {
    action(HttpHeaders.contentTypeHeader, ['application/json; charset=utf-8']);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _MockHttpClientResponse extends Stream<List<int>> implements HttpClientResponse {
  @override
  final int statusCode;
  final List<int> bytes;

  _MockHttpClientResponse(this.statusCode, this.bytes);

  @override
  int get contentLength => bytes.length;

  @override
  HttpClientResponseCompressionState get compressionState =>
      HttpClientResponseCompressionState.notCompressed;

  @override
  final HttpHeaders headers = _MockHttpHeaders();

  @override
  bool get isRedirect => false;

  @override
  bool get persistentConnection => false;

  @override
  String get reasonPhrase => 'OK';

  @override
  List<RedirectInfo> get redirects => const [];

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    return Stream<List<int>>.fromIterable([bytes]).listen(
      onData,
      onError: onError,
      onDone: onDone,
      cancelOnError: cancelOnError,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _CoinsMockState mockState;

  setUp(() async {
    mockState = _CoinsMockState();
    HttpOverrides.global = _CoinsMockHttpOverrides(mockState);
    SharedPreferences.setMockInitialValues({
      'auth_token': 'test-token',
      'user_profile': jsonEncode({
        'id': 42,
        'name': 'Alex',
        'email': 'alex@gmail.com',
        'coins_balance': 120,
      }),
    });
    await StorageService.reloadForTest();
  });

  tearDown(() {
    HttpOverrides.global = null;
    ReferralService.shareHandlerOverride = null;
  });

  testWidgets('ProfileScreen displays Nexa Coins and Refer & Earn menus and navigates', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const ProfileScreen(),
      ),
    );
    await tester.pumpAndSettle();

    final coinsMenu = find.text('Nexa Coins');
    final referMenu = find.text('Refer & Earn');

    expect(coinsMenu, findsOneWidget);
    expect(referMenu, findsOneWidget);

    await tester.ensureVisible(coinsMenu);
    await tester.tap(coinsMenu);
    await tester.pumpAndSettle();
    expect(find.byType(CoinsScreen), findsOneWidget);

    await tester.tap(find.byIcon(Icons.arrow_back_rounded));
    await tester.pumpAndSettle();

    await tester.ensureVisible(referMenu);
    await tester.tap(referMenu);
    await tester.pumpAndSettle();
    expect(find.byType(ReferEarnScreen), findsOneWidget);
  });

  testWidgets('CoinsScreen shows balance, Purchase search (excluding 0 stock), Purchased search, and History', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const CoinsScreen(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('120'), findsOneWidget);
    expect(find.text('Purchase (1)'), findsOneWidget);
    expect(find.text('BookMyShow ₹100 Voucher'), findsOneWidget);
    expect(find.text('Out of Stock Card'), findsNothing);
    expect(find.text('Zero Flag Card'), findsNothing);
    expect(find.textContaining('left'), findsNothing);

    // Search filter on Purchase tab
    final searchField = find.byType(TextField);
    await tester.ensureVisible(searchField);
    await tester.enterText(searchField, 'Nonexistent');
    await tester.pumpAndSettle();
    expect(find.text('BookMyShow ₹100 Voucher'), findsNothing);

    await tester.enterText(searchField, 'BookMyShow');
    await tester.pumpAndSettle();
    expect(find.text('BookMyShow ₹100 Voucher'), findsOneWidget);

    // Clear search and switch to Purchased tab
    await tester.enterText(searchField, '');
    await tester.pumpAndSettle();
    final purchasedTab = find.text('Purchased (1)');
    await tester.ensureVisible(purchasedTab);
    await tester.tap(purchasedTab);
    await tester.pumpAndSettle();

    expect(find.text('Amazon ₹50 Gift Card'), findsOneWidget);
    expect(find.text('AMZ-XYZ-777'), findsOneWidget);

    // Switch to History (10) tab
    final historyTab = find.text('History (10)');
    await tester.ensureVisible(historyTab);
    await tester.tap(historyTab);
    await tester.pumpAndSettle();
    expect(find.text('KYC Verification Bonus'), findsOneWidget);
  });

  testWidgets('ReferEarnScreen generates QM referral code and renders milestones', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const ReferEarnScreen(),
      ),
    );
    await tester.pumpAndSettle();

    final createBtn = find.text('Create Referral Code');
    expect(createBtn, findsOneWidget);

    await tester.tap(createBtn);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();

    expect(find.text('QM9K4P2X'), findsOneWidget);
    expect(find.text('Sam'), findsOneWidget);
  });

  test('ReferralService builds Quickmate share message, resolves link fallback, and bundles cover asset', () async {
    final assetData = await rootBundle.load(ReferralService.referCoverAssetPath);
    expect(assetData.lengthInBytes, greaterThan(1000));

    final fallbackLink = ReferralService.resolveReferralLink('QMHT8PS5', null);
    expect(fallbackLink, 'https://quickmate.nexasonic.com/register?ref=QMHT8PS5');

    final msg = ReferralService.buildShareMessage(
      code: 'QMHT8PS5',
      link: fallbackLink,
    );
    expect(msg, contains('Introducing Quickmate!'));
    expect(msg, contains('Find Nearby Workers'));
    expect(msg, contains('Create Service Cards'));
    expect(msg, contains('Discover Live Workers Around You'));
    expect(msg, contains('Showcase Your Skills & Profile'));
    expect(msg, contains('Quickmate – Find Local Services & Live Works Near You!'));
    expect(msg, contains('QMHT8PS5'));
    expect(msg, contains(fallbackLink));
  });

  testWidgets('ReferEarnScreen shares cover image, promo message, and referral link externally', (tester) async {
    mockState.referralCode = 'QMHT8PS5';
    final List<ShareParams> capturedShares = [];
    ReferralService.shareHandlerOverride = (params) async {
      capturedShares.add(params);
      return const ShareResult('whatsapp', ShareResultStatus.success);
    };

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const ReferEarnScreen(),
      ),
    );
    await tester.pumpAndSettle();

    final topShareBtn = find.text('Share Invite (Image & Link)');
    expect(topShareBtn, findsOneWidget);
    await tester.ensureVisible(topShareBtn);
    await tester.tap(topShareBtn);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pumpAndSettle();

    final posterShareBtn = find.text('Share via WhatsApp / Apps');
    expect(posterShareBtn, findsOneWidget);
    await tester.ensureVisible(posterShareBtn);
    await tester.tap(posterShareBtn);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pumpAndSettle();

    expect(capturedShares.length, 2);
    for (final params in capturedShares) {
      expect(params.files, isNotNull);
      expect(params.files!.length, 1);
      expect(params.files!.first.mimeType, 'image/jpeg');
      expect(params.fileNameOverrides, ['quickmate_invite.jpg']);
      final sharedBytes = await tester.runAsync(() => params.files!.first.readAsBytes());
      expect(sharedBytes, isNotNull);
      expect(sharedBytes!.length, greaterThan(1000));
      expect(params.text, contains('Introducing Quickmate!'));
      expect(params.text, contains('QMHT8PS5'));
      expect(params.text, contains('https://quickmate.nexasonic.com/register?ref=QMHT8PS5'));
      expect(params.sharePositionOrigin, isNotNull);
    }
  });

  testWidgets('SignupScreen renders optional referral code input', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const SignupScreen(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Referral Code (Optional)'), findsOneWidget);
  });
}
