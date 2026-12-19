import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:quickmate/core/api_config.dart';
import 'package:quickmate/core/app_language.dart';
import 'package:quickmate/core/app_theme.dart';
import 'package:quickmate/core/storage_service.dart';
import 'package:quickmate/home_screen.dart';
import 'package:quickmate/login_screen.dart';
import 'package:quickmate/models/live_work_card_model.dart';
import 'package:quickmate/models/subscription_models.dart';
import 'package:quickmate/screens/subscriptions_screen.dart';
import 'package:quickmate/services/app_update_service.dart';
import 'package:quickmate/services/play_billing_service.dart';
import 'package:quickmate/services/presence_service.dart';
import 'package:quickmate/widgets/discover_card_widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakePlayBillingClient implements PlayBillingClient {
  final StreamController<List<PurchaseDetails>> _controller =
      StreamController<List<PurchaseDetails>>.broadcast();

  bool available = true;
  List<ProductDetails> products = [];
  int buyNonConsumableCalls = 0;
  int buyConsumableCalls = 0;
  int completePurchaseCalls = 0;
  int restorePurchasesCalls = 0;
  PurchaseParam? lastPurchaseParam;

  @override
  Stream<List<PurchaseDetails>> get purchaseStream => _controller.stream;

  void emitPurchases(List<PurchaseDetails> purchases) {
    _controller.add(purchases);
  }

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<ProductDetailsResponse> queryProductDetails(Set<String> identifiers) async {
    return ProductDetailsResponse(
      productDetails: products.where((p) => identifiers.contains(p.id)).toList(),
      notFoundIDs: identifiers
          .where((id) => !products.any((p) => p.id == id))
          .toList(),
    );
  }

  @override
  Future<bool> buyNonConsumable({required PurchaseParam purchaseParam}) async {
    buyNonConsumableCalls++;
    lastPurchaseParam = purchaseParam;
    return true;
  }

  @override
  Future<bool> buyConsumable({
    required PurchaseParam purchaseParam,
    bool autoConsume = true,
  }) async {
    buyConsumableCalls++;
    lastPurchaseParam = purchaseParam;
    return true;
  }

  @override
  Future<void> completePurchase(PurchaseDetails purchase) async {
    completePurchaseCalls++;
  }

  @override
  Future<void> restorePurchases({String? applicationUserName}) async {
    restorePurchasesCalls++;
    _controller.add(const []);
  }

  Future<void> dispose() => _controller.close();
}

class _TestBackendState {
  bool activatedPro = false;
  Map<String, dynamic>? lastVerifyPayload;
}

class _DualBillingHttpOverrides extends HttpOverrides {
  final _TestBackendState state;

  _DualBillingHttpOverrides(this.state);

  @override
  HttpClient createHttpClient(SecurityContext? context) =>
      _DualBillingHttpClient(state);
}

class _DualBillingHttpClient implements HttpClient {
  final _TestBackendState state;

  _DualBillingHttpClient(this.state);

  @override
  bool autoUncompress = true;

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async =>
      _DualBillingHttpRequest(method, url, state);

  @override
  Future<HttpClientRequest> getUrl(Uri url) => openUrl('GET', url);

  @override
  void close({bool force = false}) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _DualBillingHttpRequest implements HttpClientRequest {
  @override
  final String method;
  final Uri url;
  final _TestBackendState state;
  final _DualBillingHttpHeaders _headers = _DualBillingHttpHeaders();
  final List<int> _bodyBytes = [];

  _DualBillingHttpRequest(this.method, this.url, this.state);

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
  void add(List<int> data) => _bodyBytes.addAll(data);

  @override
  Future<void> addStream(Stream<List<int>> stream) async {
    await for (final chunk in stream) {
      _bodyBytes.addAll(chunk);
    }
  }

  @override
  void write(Object? object) {
    if (object != null) {
      _bodyBytes.addAll(utf8.encode(object.toString()));
    }
  }

  @override
  Future<HttpClientResponse> close() {
    final path = url.path;
    final rawBody = _bodyBytes.isNotEmpty ? utf8.decode(_bodyBytes) : '';
    Map<String, dynamic> decodedBody = {};
    if (rawBody.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawBody);
        if (decoded is Map<String, dynamic>) {
          decodedBody = decoded;
        }
      } catch (_) {}
    }

    Map<String, dynamic> payload;
    int statusCode = 200;

    if (path.endsWith('/auth/login')) {
      payload = {
        'success': true,
        'message': 'Logged in successfully',
        'data': {
          'token': 'test-token-first-login',
          'user': {
            'id': 88,
            'name': 'First Timer',
            'email': 'first@quickmate.test',
            'account_type': 'normal',
            'role_selected': false,
          },
        },
      };
    } else if (path.endsWith('/user/profile')) {
      payload = {
        'success': true,
        'data': {
          'id': 88,
          'name': 'First Timer',
          'email': 'first@quickmate.test',
          'account_type': 'normal',
          'role_selected': false,
        },
      };
    } else if (path.endsWith('/home')) {
      payload = {
        'success': true,
        'data': {
          'live_works': [],
          'services': [],
          'transports': [],
          'jobs': [],
          'freelancers': [],
          'businesses': [],
          'categories': [],
          'stats': {},
          'app_version': {
            'min_version_code': 1,
            'latest_version_code': 1,
            'force_update_enabled': false,
            'soft_update_enabled': false,
            'play_store_url':
                'https://play.google.com/store/apps/details?id=com.nexasonic.quickmate',
          },
        },
      };
    } else if (path.endsWith('/app-config')) {
      payload = {
        'success': true,
        'data': {
          'app_version': {
            'min_version_code': 1,
            'latest_version_code': 1,
            'force_update_enabled': false,
            'soft_update_enabled': false,
            'play_store_url':
                'https://play.google.com/store/apps/details?id=com.nexasonic.quickmate',
          },
        },
      };
    } else if (path.endsWith('/subscriptions/verify-google-play')) {
      state.activatedPro = true;
      state.lastVerifyPayload = decodedBody;
      payload = {
        'success': true,
        'message': 'Google Play subscription activated!',
        'data': {
          'transaction_id': 501,
          'active_subscription': {
            'id': 91,
            'plan_id': 2,
            'title': 'Pro Monthly',
            'amount_paid': 299,
            'currency': 'INR',
            'expiry_days': 30,
            'is_lifetime': false,
            'expiry_label': '30 days left',
            'status': 'active',
            'ads_enabled': false,
            'ads_interval_minutes': 0,
            'ads_label': 'Ad-Free',
            'billing_type': 'recurring',
            'is_recurring': true,
            'auto_renew': true,
            'billing_provider': 'google_play',
            'billing_cycle_label': 'Monthly',
            'limits': {'freelancer': 10},
          },
        },
      };
    } else if (path.endsWith('/subscriptions')) {
      payload = {
        'success': true,
        'data': {
          'active_subscription': state.activatedPro
              ? {
                  'id': 91,
                  'plan_id': 2,
                  'title': 'Pro Monthly',
                  'amount_paid': 299,
                  'currency': 'INR',
                  'expiry_days': 30,
                  'is_lifetime': false,
                  'expiry_label': '30 days left',
                  'status': 'active',
                  'ads_enabled': false,
                  'ads_interval_minutes': 0,
                  'ads_label': 'Ad-Free',
                  'billing_type': 'recurring',
                  'is_recurring': true,
                  'auto_renew': true,
                  'billing_provider': 'google_play',
                  'billing_cycle_label': 'Monthly',
                  'limits': {'freelancer': 10},
                }
              : null,
          'usage': [],
          'plans': [
            {
              'id': 2,
              'title': 'Pro Monthly',
              'slug': 'pro-monthly',
              'description': 'Monthly recurring Google Play membership',
              'amount': 299,
              'formatted_amount': '₹299',
              'currency': 'INR',
              'is_free': false,
              'expiry_days': 30,
              'expiry_label': '30 Days',
              'ads_enabled': false,
              'ads_interval_minutes': 0,
              'ads_label': 'Ad-Free',
              'billing_type': 'recurring',
              'is_recurring': true,
              'recurring_interval': 'month',
              'recurring_interval_count': 1,
              'billing_cycle_label': 'Monthly',
              'google_play_product_id': 'quickmate_pro_sub',
              'google_play_base_plan_id': 'monthly-base',
              'is_current': state.activatedPro,
              'can_select': !state.activatedPro,
              'action_state': state.activatedPro ? 'current' : 'subscribe',
              'role_limits': [
                {
                  'key': 'freelancer',
                  'label': 'Freelancer Cards',
                  'limit': 10,
                  'is_unlimited': false,
                },
              ],
            },
          ],
          'account_type': 'freelancer',
          'account_type_label': 'Freelancer / Service',
        },
      };
    } else if (path.endsWith('/chat/unread-count')) {
      payload = {'success': true, 'data': {'unread_count': 0}};
    } else {
      payload = {'success': true, 'data': {}};
    }

    return Future.value(
      _DualBillingHttpResponse(jsonEncode(payload), statusCode),
    );
  }

  @override
  Future<HttpClientResponse> get done => close();

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _DualBillingHttpHeaders implements HttpHeaders {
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

class _DualBillingHttpResponse extends Stream<List<int>>
    implements HttpClientResponse {
  final List<int> _bytes;
  @override
  final int statusCode;

  _DualBillingHttpResponse(String body, this.statusCode)
      : _bytes = utf8.encode(body);

  @override
  int get contentLength => _bytes.length;

  @override
  HttpClientResponseCompressionState get compressionState =>
      HttpClientResponseCompressionState.notCompressed;

  @override
  final HttpHeaders headers = _DualBillingHttpHeaders();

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
    return Stream<List<int>>.fromIterable([_bytes]).listen(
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
  late HttpOverrides? previousHttpOverrides;
  late _TestBackendState backendState;

  setUp(() async {
    previousHttpOverrides = HttpOverrides.current;
    backendState = _TestBackendState();
    HttpOverrides.global = _DualBillingHttpOverrides(backendState);

    SharedPreferences.setMockInitialValues({});
    await StorageService.init();
    AppLanguage.currentLanguageCode = 'en';
    appLocaleNotifier.value = const Locale('en');
    AppUpdateService.resetForTest();
    PlayBillingService.resetForTest();
  });

  tearDown(() {
    HttpOverrides.global = previousHttpOverrides;
    AppUpdateService.resetForTest();
    PlayBillingService.resetForTest();
    PresenceService.stopPeriodicPing();
  });

  test('ApiConfig points to live quickmate.nexasonic.com endpoints over HTTPS', () {
    expect(ApiConfig.originUrl, 'https://quickmate.nexasonic.com');
    expect(ApiConfig.baseUrl, 'https://quickmate.nexasonic.com/api/v1');
    expect(ApiConfig.appConfig, 'https://quickmate.nexasonic.com/api/v1/app-config');
    expect(
      ApiConfig.verifyGooglePlaySubscription,
      'https://quickmate.nexasonic.com/api/v1/subscriptions/verify-google-play',
    );
  });

  test('PlayBillingService.resolveProductForPlan matches exact Google Play basePlanId', () {
    final wrapper = ProductDetailsWrapper(
      description: 'QuickMate Pro',
      name: 'Pro',
      productId: 'quickmate_pro_sub',
      productType: ProductType.subs,
      title: 'QuickMate Pro',
      subscriptionOfferDetails: const [
        SubscriptionOfferDetailsWrapper(
          basePlanId: 'monthly-base',
          offerId: null,
          offerTags: ['monthly'],
          offerIdToken: 'token-monthly',
          pricingPhases: [
            PricingPhaseWrapper(
              billingCycleCount: 0,
              billingPeriod: 'P1M',
              formattedPrice: '₹299.00',
              priceAmountMicros: 299000000,
              priceCurrencyCode: 'INR',
              recurrenceMode: RecurrenceMode.infiniteRecurring,
            ),
          ],
        ),
        SubscriptionOfferDetailsWrapper(
          basePlanId: 'yearly-base',
          offerId: null,
          offerTags: ['yearly'],
          offerIdToken: 'token-yearly',
          pricingPhases: [
            PricingPhaseWrapper(
              billingCycleCount: 0,
              billingPeriod: 'P1Y',
              formattedPrice: '₹2,499.00',
              priceAmountMicros: 2499000000,
              priceCurrencyCode: 'INR',
              recurrenceMode: RecurrenceMode.infiniteRecurring,
            ),
          ],
        ),
      ],
    );

    final storeProducts = GooglePlayProductDetails.fromProductDetails(wrapper);
    final yearlyPlan = SubscriptionPlanItem(
      id: 5,
      title: 'Pro Yearly',
      slug: 'pro-yearly',
      description: 'Yearly recurring plan',
      amount: 2499,
      formattedAmount: '₹2,499',
      isFree: false,
      expiryDays: 365,
      expiryLabel: '365 Days',
      billingType: 'recurring',
      isRecurring: true,
      recurringInterval: 'year',
      billingCycleLabel: 'Yearly',
      googlePlayProductId: 'quickmate_pro_sub',
      googlePlayBasePlanId: 'yearly-base',
    );

    final resolved = PlayBillingService.resolveProductForPlan(storeProducts, yearlyPlan);
    expect(resolved, isNotNull);
    expect(resolved, isA<GooglePlayProductDetails>());
    expect((resolved as GooglePlayProductDetails).offerToken, 'token-yearly');
    expect(resolved.price, '₹2,499.00');
  });

  testWidgets('SubscriptionsScreen uses Google Play Billing for recurring subscriptions', (tester) async {
    await StorageService.saveToken('token-user-1');
    await StorageService.saveUser({
      'id': 77,
      'name': 'Jane',
      'account_type': 'freelancer',
      'role_selected': true,
    });

    final fakeBilling = _FakePlayBillingClient();
    fakeBilling.products = [
      ProductDetails(
        id: 'quickmate_pro_sub',
        title: 'Pro Monthly',
        description: 'Monthly recurring Google Play membership',
        price: '₹299.00',
        rawPrice: 299.0,
        currencyCode: 'INR',
        currencySymbol: '₹',
      ),
    ];
    PlayBillingService.testClientOverride = fakeBilling;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const SubscriptionsScreen(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Secured via Google Play Billing'), findsOneWidget);
    expect(find.text('Recurring'), findsOneWidget);
    expect(find.text('₹299.00'), findsOneWidget);
    expect(find.text('/ Monthly'), findsOneWidget);
    expect(
      find.text('Renews automatically via Google Play until cancelled'),
      findsOneWidget,
    );

    final subscribeBtn = find.text('Subscribe for ₹299.00');
    expect(subscribeBtn, findsOneWidget);
    await tester.ensureVisible(subscribeBtn);
    await tester.tap(subscribeBtn);
    await tester.pump();

    expect(fakeBilling.buyNonConsumableCalls, 1);
    expect(fakeBilling.buyConsumableCalls, 0);

    final purchase = PurchaseDetails(
      purchaseID: 'GPA.1234-5678-9012',
      productID: 'quickmate_pro_sub',
      verificationData: PurchaseVerificationData(
        localVerificationData: 'local',
        serverVerificationData: 'play-token-abc',
        source: 'google_play',
      ),
      transactionDate: '1700000000000',
      status: PurchaseStatus.purchased,
    )..pendingCompletePurchase = true;

    fakeBilling.emitPurchases([purchase]);
    await tester.pumpAndSettle();

    expect(backendState.lastVerifyPayload?['plan_id'], 2);
    expect(backendState.lastVerifyPayload?['product_id'], 'quickmate_pro_sub');
    expect(backendState.lastVerifyPayload?['purchase_token'], 'play-token-abc');
    expect(backendState.lastVerifyPayload?['order_id'], 'GPA.1234-5678-9012');
    expect(fakeBilling.completePurchaseCalls, 1);
    expect(find.text('Subscription Activated!'), findsOneWidget);

    await fakeBilling.dispose();
  });

  testWidgets('DiscoverFreelancerCard renders informative full-width layout with Details & Chat', (tester) async {
    final freelancerCard = LiveWorkCardModel.fromJson({
      'id': 31,
      'card_type': 'freelancer',
      'card_type_id': 5,
      'title': 'Senior Flutter & Laravel Developer',
      'price': 800,
      'price_type': 'hourly',
      'currency': 'INR',
      'location': 'Thodupuzha',
      'distance_km': 4.3,
      'views_count': 42,
      'rating': 4.8,
      'reviews_count': 9,
      'is_remote': true,
      'expertise_level': 'expert',
      'skills': ['Flutter', 'Laravel', 'REST APIs', 'UI/UX'],
      'category': {'id': 12, 'name': 'Web Development'},
      'updated_at': '2026-12-19T08:00:00Z',
      'user': {
        'id': 19,
        'name': 'Arjun Menon',
        'is_verified': true,
        'is_online': true,
        'allow_messages': true,
      },
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              SizedBox(
                width: 310,
                height: 342,
                child: DiscoverFreelancerCard(
                  item: freelancerCard,
                  onBookmarkTap: () {},
                  onChatTap: () {},
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Senior Flutter & Laravel Developer'), findsOneWidget);
    expect(find.text('Arjun Menon'), findsOneWidget);
    expect(find.text('Online'), findsOneWidget);
    expect(find.text('Remote'), findsOneWidget);
    expect(find.text('Flutter'), findsOneWidget);
    expect(find.text('Details'), findsOneWidget);
    expect(find.text('Chat'), findsOneWidget);
    expect(find.textContaining('42 views'), findsOneWidget);
    expect(find.textContaining('Thodupuzha'), findsOneWidget);
  });

  testWidgets('AppUpdateService enforces mandatory update and opens Play Store', (tester) async {
    AppUpdateService.buildNumberOverride = () async => 5;
    final launchedUris = <Uri>[];
    AppUpdateService.urlLauncherOverride = (uri) async {
      launchedUris.add(uri);
      return true;
    };

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Builder(
          builder: (ctx) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () {
                  AppUpdateService.checkForUpdate(
                    ctx,
                    appVersionPayload: {
                      'min_version_code': 6,
                      'latest_version_code': 7,
                      'force_update_enabled': true,
                      'soft_update_enabled': true,
                      'play_store_url':
                          'https://play.google.com/store/apps/details?id=com.nexasonic.quickmate',
                    },
                  );
                },
                child: const Text('Check Version'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Check Version'));
    await tester.pumpAndSettle();

    expect(find.text('Update Required'), findsOneWidget);
    expect(find.text('Later'), findsNothing);
    expect(find.text('Update Now'), findsOneWidget);

    await tester.tap(find.text('Update Now'));
    await tester.pumpAndSettle();

    expect(launchedUris, isNotEmpty);
    expect(
      launchedUris.first.toString(),
      'market://details?id=com.nexasonic.quickmate',
    );
  });

  testWidgets('AppUpdateService allows deferring optional update once per session', (tester) async {
    AppUpdateService.buildNumberOverride = () async => 6;
    late BuildContext capturedCtx;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Builder(
          builder: (ctx) {
            capturedCtx = ctx;
            return const Scaffold(body: SizedBox.shrink());
          },
        ),
      ),
    );

    final payload = {
      'min_version_code': 5,
      'latest_version_code': 7,
      'force_update_enabled': true,
      'soft_update_enabled': true,
      'play_store_url':
          'https://play.google.com/store/apps/details?id=com.nexasonic.quickmate',
    };

    unawaited(AppUpdateService.checkForUpdate(capturedCtx, appVersionPayload: payload));
    await tester.pumpAndSettle();

    expect(find.text('Update Available'), findsOneWidget);
    expect(find.text('Later'), findsOneWidget);

    await tester.tap(find.text('Later'));
    await tester.pumpAndSettle();

    unawaited(AppUpdateService.checkForUpdate(capturedCtx, appVersionPayload: payload));
    await tester.pumpAndSettle();
    expect(find.text('Update Available'), findsNothing);
  });

  testWidgets('First-time login redirects from sub-screen to HomeScreen and shows role selection modal only there', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Builder(
          builder: (ctx) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () {
                  Navigator.push(
                    ctx,
                    MaterialPageRoute(builder: (_) => const LoginScreen()),
                  );
                },
                child: const Text('Open Login From SubScreen'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open Login From SubScreen'));
    await tester.pumpAndSettle();

    final fields = find.byType(TextField);
    expect(fields, findsNWidgets(2));
    await tester.enterText(fields.at(0), 'first@quickmate.test');
    await tester.enterText(fields.at(1), 'Secret123!');

    final signInFinder = find.text(AppLanguage.trCode('sign_in'));
    expect(signInFinder, findsWidgets);
    await tester.ensureVisible(signInFinder.first);
    await tester.tap(signInFinder.first);
    await tester.pumpAndSettle();

    // Clears back-stack to HomeScreen rather than popping to previous non-Home screen
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.text('Open Login From SubScreen'), findsNothing);
    // HomeScreen shows first-time account type selection modal
    expect(find.text(AppLanguage.trCode('choose_account_type')), findsOneWidget);

    PresenceService.stopPeriodicPing();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
