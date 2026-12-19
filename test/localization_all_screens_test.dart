import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:quickmate/core/app_language.dart';
import 'package:quickmate/core/app_theme.dart';
import 'package:quickmate/core/storage_service.dart';
import 'package:quickmate/discover_screen.dart';
import 'package:quickmate/map_view_screen.dart';
import 'package:quickmate/models/card_type.dart';
import 'package:quickmate/my_cards_screen.dart';
import 'package:quickmate/profile_screen.dart';
import 'package:quickmate/screens/coins_screen.dart';
import 'package:quickmate/screens/help_support_screen.dart';
import 'package:quickmate/screens/refer_earn_screen.dart';
import 'package:quickmate/screens/subscriptions_screen.dart';

class _I18nMockHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) => _MockHttpClient();
}

class _MockHttpClient implements HttpClient {
  @override
  bool autoUncompress = true;

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async {
    return _MockHttpClientRequest(method, url);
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
  final Completer<HttpClientResponse> _done = Completer<HttpClientResponse>();
  final _MockHttpHeaders _headers = _MockHttpHeaders();

  _MockHttpClientRequest(this.method, this.url);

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
          'account_type': 'freelancer',
          'coins_balance': 1,
          'coins_earned': 1,
          'coins_redeemed': 0,
          'referral_code': 'QMHT8PS5',
          'active_subscription': {
            'id': 1,
            'title': 'Free Starter Plan',
            'expiry_label': 'No Expiry',
            'ads_label': 'Ad-Free',
            'is_lifetime': true,
            'status': 'active',
          },
          'profile': {'show_location': true},
        },
      };
    } else if (path.endsWith('/subscriptions') || path.endsWith('/subscriptions/overview')) {
      payload = {
        'success': true,
        'data': {
          'active_subscription': {
            'id': 1,
            'plan_id': 1,
            'title': 'Free Starter Plan',
            'amount_paid': 0,
            'currency': 'INR',
            'expiry_days': 0,
            'is_lifetime': true,
            'expiry_label': 'No Expiry',
            'status': 'active',
            'ads_enabled': false,
            'ads_interval_minutes': 0,
            'ads_label': 'Ad-Free',
            'limits': {},
          },
          'usage': [
            {
              'key': 'live_work',
              'label': 'Live Work Cards',
              'singular': 'Live Work Card',
              'used': 1,
              'limit': 0,
              'is_unlimited': true,
              'can_create': true,
              'has_subscription': true,
            },
            {
              'key': 'service',
              'label': 'Service Cards',
              'singular': 'Service Card',
              'used': 0,
              'limit': 0,
              'is_unlimited': true,
              'can_create': true,
              'has_subscription': true,
            },
            {
              'key': 'transport',
              'label': 'Transport Cards',
              'singular': 'Transport Card',
              'used': 0,
              'limit': 0,
              'is_unlimited': true,
              'can_create': true,
              'has_subscription': true,
            },
            {
              'key': 'freelancer',
              'label': 'Freelancer Cards',
              'singular': 'Freelancer Card',
              'used': 0,
              'limit': 0,
              'is_unlimited': true,
              'can_create': true,
              'has_subscription': true,
            },
          ],
          'plans': [
            {
              'id': 1,
              'title': 'Free Starter Plan',
              'slug': 'free-starter',
              'description':
                  'Default free plan for all QuickMate members with unlimited starter access.',
              'badge_text': 'Default',
              'features': ['Unlimited Live Work & Role Cards'],
              'amount': 0,
              'formatted_amount': 'Free',
              'is_free': true,
              'expiry_days': 0,
              'expiry_label': 'No Expiry',
              'ads_enabled': false,
              'ads_interval_minutes': 0,
              'ads_label': 'Ad-Free',
              'is_default': true,
              'is_current': true,
              'can_select': false,
              'action_state': 'current',
              'role_limits': [
                {
                  'key': 'live_work',
                  'label': 'Live Work Cards',
                  'limit': 0,
                  'is_unlimited': true,
                },
              ],
            },
          ],
          'account_type': 'freelancer',
          'account_type_label': 'Freelancer / Service',
        },
      };
    } else if (path.endsWith('/coins/summary')) {
      payload = {
        'success': true,
        'data': {
          'coins_balance': 1,
          'coins_earned': 1,
          'coins_redeemed': 0,
          'purchased_count': 0,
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
          'transactions': [],
        },
      };
    } else if (path.endsWith('/coins/gift-cards') || path.endsWith('/coins/purchased-cards')) {
      payload = {'success': true, 'data': []};
    } else if (path.endsWith('/referrals')) {
      payload = {
        'success': true,
        'data': {
          'referral_code': 'QMHT8PS5',
          'referral_link': 'https://quickmate.nexasonic.com/register?ref=QMHT8PS5',
          'rules': {
            'verification_reward_coins': 10,
            'referral_first_card_reward_coins': 5,
            'referral_verified_reward_coins': 20,
          },
          'stats': {
            'total_invited': 0,
            'first_card_count': 0,
            'verified_count': 0,
            'total_coins_earned': 0,
          },
          'referrals': [],
        },
      };
    } else if (path.endsWith('/categories')) {
      payload = {
        'success': true,
        'data': [
          {'id': 1, 'name': 'Restaurant & Food', 'type': 5},
          {'id': 2, 'name': 'Retail Store', 'type': 5},
          {'id': 3, 'name': 'Beauty & Salon', 'type': 5},
        ],
      };
    } else if (path.endsWith('/map/cards')) {
      payload = {'success': true, 'data': {'pins': []}};
    } else if (path.endsWith('/my-live-works') ||
        path.endsWith('/live-works')) {
      payload = {'success': true, 'data': []};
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
  String? value(String name) =>
      name.toLowerCase() == HttpHeaders.contentTypeHeader
          ? 'application/json; charset=utf-8'
          : null;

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

  setUp(() async {
    HttpOverrides.global = _I18nMockHttpOverrides();
    SharedPreferences.setMockInitialValues({
      'auth_token': 'test-token',
      'user_profile': jsonEncode({
        'id': 42,
        'name': 'Alex',
        'email': 'alex@gmail.com',
        'account_type': 'freelancer',
        'coins_balance': 1,
        'active_subscription': {
          'id': 1,
          'title': 'Free Starter Plan',
          'expiry_label': 'No Expiry',
          'ads_label': 'Ad-Free',
          'is_lifetime': true,
          'status': 'active',
        },
      }),
    });
    await StorageService.reloadForTest();
    AppLanguage.currentLanguageCode = 'ml';
    appLocaleNotifier.value = const Locale('ml');
  });

  tearDown(() {
    AppLanguage.currentLanguageCode = 'en';
    appLocaleNotifier.value = const Locale('en');
    HttpOverrides.global = null;
  });

  test('All non-English languages translate backend helpers and categories cleanly', () {
    for (final lang in ['hi', 'ml', 'ta', 'te', 'kn']) {
      appLocaleNotifier.value = Locale(lang);
      expect(AppLanguage.trCode('nexa_coins'), isNot('Nexa Coins'));
      expect(AppLanguage.trCode('refer_and_earn'), isNot('Refer & Earn'));
      expect(AppLanguage.trCode('subscriptions'), isNot('Subscriptions'));
      expect(AppLanguage.trCode('service'), isNot('Service'));
      expect(AppLanguage.trCode('transport'), isNot('Transport'));
      expect(AppLanguage.trCode('job'), isNot('Job'));
      expect(AppLanguage.translateCategoryName('Restaurant & Food'), isNot('Restaurant & Food'));
      expect(AppLanguage.translateCategoryName('Retail Store'), isNot('Retail Store'));
      expect(AppLanguage.translateCategoryName('Beauty & Salon'), isNot('Beauty & Salon'));
      expect(AppLanguage.translateSubscriptionTitle('Free Starter Plan'), isNot('Free Starter Plan'));
      expect(AppLanguage.translateExpiryLabel('No Expiry'), isNot('No Expiry'));
      expect(AppLanguage.translateAdsLabel('Ad-Free'), isNot('Ad-Free'));
      expect(AppLanguage.translateAmountLabel('Free'), isNot('Free'));
      expect(AppLanguage.translateUsageLabel('transport'), isNot('Transport Cards'));
      expect(AppLanguage.translateAccountType('freelancer'), isNot('Freelancer / Service'));
    }
  });

  testWidgets('ProfileScreen translates Nexa Coins, Refer & Earn, Subscriptions and Privacy in ml', (tester) async {
    await tester.pumpWidget(MaterialApp(theme: AppTheme.lightTheme, home: const ProfileScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Nexa Coins'), findsNothing);
    expect(find.text('Refer & Earn'), findsNothing);
    expect(find.text('Subscriptions'), findsNothing);
    expect(find.textContaining('Free Starter Plan'), findsNothing);
    expect(find.textContaining('Phone, WhatsApp, social links'), findsNothing);

    expect(find.text('നെക്സ കോയിനുകൾ'), findsOneWidget);
    expect(find.text('റഫർ ചെയ്ത് നേടൂ'), findsOneWidget);
    expect(find.text('സബ്സ്ക്രിപ്ഷനുകൾ'), findsOneWidget);
  });

  testWidgets('ReferEarnScreen renders in Malayalam with zero English leaks', (tester) async {
    await tester.pumpWidget(MaterialApp(theme: AppTheme.lightTheme, home: const ReferEarnScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Refer & Earn'), findsNothing);
    expect(find.text('Invite Friends & Earn'), findsNothing);
    expect(find.text('How It Works'), findsNothing);
    expect(find.text('Your Referrals'), findsNothing);
    expect(find.text('Copy Invite Link'), findsNothing);
    expect(find.text('Friend signs up with your code'), findsNothing);

    expect(find.text('റഫർ ചെയ്ത് നേടൂ'), findsOneWidget);
    expect(find.text('സുഹൃത്തുക്കളെ ക്ഷണിച്ച് നേടൂ'), findsOneWidget);
    expect(find.text('ഇത് എങ്ങനെ പ്രവർത്തിക്കുന്നു'), findsOneWidget);
  });

  testWidgets('CoinsScreen renders in Malayalam with zero English leaks', (tester) async {
    await tester.pumpWidget(MaterialApp(theme: AppTheme.lightTheme, home: const CoinsScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Nexa Coins'), findsNothing);
    expect(find.text('Coins Balance'), findsNothing);
    expect(find.text('Earn Rules'), findsNothing);
    expect(find.text('Search gift cards...'), findsNothing);
    expect(find.text('No Gift Cards Available'), findsNothing);

    expect(find.text('നെക്സ കോയിനുകൾ'), findsOneWidget);
    expect(find.text('കോയിൻ ബാലൻസ്'), findsOneWidget);
    expect(find.text('ഗിഫ്റ്റ് കാർഡുകളൊന്നും ലഭ്യമല്ല'), findsOneWidget);
  });

  testWidgets('SubscriptionsScreen renders plans & backend labels in Malayalam', (tester) async {
    await tester.pumpWidget(MaterialApp(theme: AppTheme.lightTheme, home: const SubscriptionsScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Subscriptions'), findsNothing);
    expect(find.text('CURRENT ACTIVE PLAN'), findsNothing);
    expect(find.text('Free Starter Plan'), findsNothing);
    expect(find.text('No Expiry'), findsNothing);
    expect(find.text('Ad-Free'), findsNothing);
    expect(find.text('Your Card & Business Usage'), findsNothing);
    expect(find.text('Live Work Cards'), findsNothing);
    expect(find.text('Freelancer / Service Plans'), findsNothing);
    expect(find.text('Default'), findsNothing);
    expect(find.text('Unlimited'), findsNothing);

    expect(find.text('സബ്സ്ക്രിപ്ഷനുകൾ'), findsOneWidget);
    expect(find.text('നിലവിലെ സജീവ പ്ലാൻ'), findsWidgets);
    expect(find.text('സൗജന്യ സ്റ്റാർട്ടർ പ്ലാൻ'), findsWidgets);
    expect(find.text('കാലാവധി ഇല്ല'), findsOneWidget);
    expect(find.text('പരസ്യങ്ങളില്ല'), findsWidgets);
  });

  testWidgets('DiscoverScreen, MyCardsScreen, MapViewScreen & HelpSupportScreen translate in ml', (tester) async {
    await tester.pumpWidget(MaterialApp(theme: AppTheme.lightTheme, home: const DiscoverScreen(initialCardType: CardType.business)));
    await tester.pumpAndSettle();
    expect(find.text('Local shops, menus, offers & storefronts'), findsNothing);
    expect(find.text('Live Works'), findsNothing);
    expect(find.text('Services'), findsNothing);
    expect(find.text('Transport'), findsNothing);
    expect(find.text('Local Businesses & Stores'), findsNothing);
    expect(find.text('പ്രാദേശിക ബിസിനസുകളും കടകളും'), findsOneWidget);

    await tester.pumpWidget(MaterialApp(theme: AppTheme.lightTheme, home: const MyCardsScreen()));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('ഗതാഗതം').first);
    await tester.pumpAndSettle();
    expect(find.text('Transport Cards'), findsNothing);
    expect(find.text('No Transport cards found'), findsNothing);
    expect(find.text('Plans'), findsNothing);
    expect(find.text('ഗതാഗതം കാർഡുകൾ'), findsOneWidget);
    expect(find.text('പ്ലാനുകൾ'), findsOneWidget);

    await tester.pumpWidget(MaterialApp(theme: AppTheme.lightTheme, home: const MapViewScreen()));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Service'), findsNothing);
    expect(find.text('Transport'), findsNothing);
    expect(find.text('Job'), findsNothing);
    expect(find.text('സേവനം'), findsOneWidget);
    expect(find.text('ഗതാഗതം'), findsOneWidget);
    expect(find.text('ജോലി'), findsOneWidget);

    await tester.pumpWidget(MaterialApp(theme: AppTheme.lightTheme, home: const HelpSupportScreen()));
    await tester.pumpAndSettle();
    expect(find.text('Account Management'), findsNothing);
    expect(find.text('Delete Account'), findsNothing);
    expect(find.text('അക്കൗണ്ട് മാനേജ്‌മെന്റ്'), findsOneWidget);
  });
}
