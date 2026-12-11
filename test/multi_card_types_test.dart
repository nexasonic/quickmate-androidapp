import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:quickmate/card_detail_screen.dart';
import 'package:quickmate/chat_detail_screen.dart';
import 'package:quickmate/core/storage_service.dart';
import 'package:quickmate/discover_screen.dart';
import 'package:quickmate/models/card_type.dart';
import 'package:quickmate/models/live_work_card_model.dart';
import 'package:quickmate/my_cards_screen.dart';
import 'package:quickmate/screens/saved_cards_screen.dart';
import 'package:quickmate/services/live_work_service.dart';
import 'package:quickmate/services/presence_service.dart';

class _RecordedHttpCall {
  final String method;
  final Uri url;
  final String body;

  const _RecordedHttpCall(this.method, this.url, this.body);
}

class _MockMultiTypeHttpOverrides extends HttpOverrides {
  final List<_RecordedHttpCall> calls = [];
  String myCardsAccountType = 'freelancer';
  List<Map<String, dynamic>> myCardsFixture = [];
  bool returnSavedTransportOnly = false;

  @override
  HttpClient createHttpClient(SecurityContext? context) => _MockHttpClient(this);
}

class _MockHttpClient implements HttpClient {
  final _MockMultiTypeHttpOverrides config;

  _MockHttpClient(this.config);

  @override
  bool autoUncompress = true;

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async {
    return _MockHttpRequest(method, url, config);
  }

  @override
  Future<HttpClientRequest> getUrl(Uri url) => openUrl('GET', url);

  @override
  Future<HttpClientRequest> postUrl(Uri url) => openUrl('POST', url);

  @override
  Future<HttpClientRequest> putUrl(Uri url) => openUrl('PUT', url);

  @override
  Future<HttpClientRequest> patchUrl(Uri url) => openUrl('PATCH', url);

  @override
  Future<HttpClientRequest> deleteUrl(Uri url) => openUrl('DELETE', url);

  @override
  void close({bool force = false}) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _MockHttpHeaders implements HttpHeaders {
  final Map<String, String> values = {};

  @override
  void add(String name, Object value, {bool preserveHeaderCase = false}) {
    values[name.toLowerCase()] = value.toString();
  }

  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {
    values[name.toLowerCase()] = value.toString();
  }

  @override
  void forEach(void Function(String name, List<String> values) action) {
    values.forEach((k, v) => action(k, [v]));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _MockHttpResponse extends Stream<List<int>> implements HttpClientResponse {
  @override
  final int statusCode;
  final List<int> _bytes;

  _MockHttpResponse(this.statusCode, String body) : _bytes = utf8.encode(body);

  @override
  int get contentLength => _bytes.length;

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
  HttpClientResponseCompressionState get compressionState =>
      HttpClientResponseCompressionState.notCompressed;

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

class _MockHttpRequest implements HttpClientRequest {
  @override
  final String method;
  final Uri url;
  final _MockMultiTypeHttpOverrides config;
  final Completer<HttpClientResponse> _done = Completer<HttpClientResponse>();
  final BytesBuilder _bodyBytes = BytesBuilder();

  _MockHttpRequest(this.method, this.url, this.config);

  @override
  final HttpHeaders headers = _MockHttpHeaders();

  @override
  Encoding encoding = utf8;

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
  Future<HttpClientResponse> get done => _done.future;

  @override
  void add(List<int> data) => _bodyBytes.add(data);

  @override
  Future<void> addStream(Stream<List<int>> stream) async {
    await for (final chunk in stream) {
      _bodyBytes.add(chunk);
    }
  }

  @override
  Future<HttpClientResponse> close() async {
    final bodyStr = utf8.decode(_bodyBytes.takeBytes(), allowMalformed: true);
    config.calls.add(_RecordedHttpCall(method, url, bodyStr));

    final response = _MockHttpResponse(200, _routeResponse(method, url, bodyStr));
    if (!_done.isCompleted) {
      _done.complete(response);
    }
    return response;
  }

  String _routeResponse(String method, Uri url, String bodyStr) {
    final path = url.path;

    if (path.endsWith('/categories')) {
      final type = int.tryParse(url.queryParameters['type'] ?? '1') ?? 1;
      if (type == 6) {
        return jsonEncode({
          'success': true,
          'data': [
            {'id': 601, 'name': 'Taxi & Cab', 'type': 6},
            {'id': 602, 'name': 'Cargo Mini Van', 'type': 6},
          ],
        });
      }
      return jsonEncode({
        'success': true,
        'data': [
          {'id': 101, 'name': 'Quick Helpers', 'type': type},
          {'id': 102, 'name': 'Others', 'type': type},
        ],
      });
    }

    if (path.endsWith('/cards/live-works')) {
      return jsonEncode({
        'success': true,
        'data': [
          {
            'id': 10,
            'card_type': 'live_work',
            'card_type_id': 1,
            'title': 'Emergency Plumber',
            'description': 'Fix leaking tap now',
            'price': 500,
            'price_type': 'fixed',
            'status': 1,
            'work_type': 'Repair',
            'is_urgent': true,
            'user': {'id': 2, 'name': 'Ravi Kumar', 'is_online': true},
            'category': {'id': 101, 'name': 'Plumbing', 'type': 1},
          },
        ],
        'meta': {'current_page': 1, 'last_page': 1, 'total': 1, 'has_more': false},
      });
    }

    if (path.endsWith('/cards/services')) {
      return jsonEncode({
        'success': true,
        'data': [
          {
            'id': 20,
            'card_type': 'service',
            'card_type_id': 2,
            'title': 'Home AC Servicing',
            'description': 'Split & window AC cleaning',
            'price': 799,
            'price_type': 'fixed',
            'price_unit': 'per unit',
            'available_days': 'Mon - Sat',
            'available_timing': '09:00 AM - 06:00 PM',
            'tools_used': ['Pressure Washer'],
            'status': 1,
            'user': {'id': 3, 'name': 'CoolAir Tech'},
            'category': {'id': 201, 'name': 'Appliance Repair', 'type': 2},
          },
        ],
        'meta': {'current_page': 1, 'last_page': 1, 'total': 1, 'has_more': false},
      });
    }

    if (path.endsWith('/cards/transport')) {
      return jsonEncode({
        'success': true,
        'data': [
          {
            'id': 51,
            'card_type': 'transport',
            'card_type_id': 6,
            'title': 'Airport Sedan Pickup',
            'description': 'Clean Toyota Etios AC Sedan',
            'transport_type': 'passenger',
            'vehicle_make': 'Toyota',
            'vehicle_model': 'Etios',
            'passenger_capacity': 4,
            'price': 18,
            'price_type': 'per_km',
            'price_unit': 'km',
            'features': ['AC', 'Luggage Carrier'],
            'status': 1,
            'user': {'id': 4, 'name': 'Suresh Travels'},
            'category': {'id': 601, 'name': 'Taxi & Cab', 'type': 6},
          },
        ],
        'meta': {'current_page': 1, 'last_page': 1, 'total': 1, 'has_more': false},
      });
    }

    if (path.endsWith('/cards/transport/51')) {
      return jsonEncode({
        'success': true,
        'data': {
          'id': 51,
          'card_type': 'transport',
          'card_type_id': 6,
          'title': 'Airport Sedan Pickup',
          'description': 'Clean Toyota Etios AC Sedan',
          'transport_type': 'passenger',
          'vehicle_make': 'Toyota',
          'vehicle_model': 'Etios',
          'passenger_capacity': 4,
          'price': 18,
          'price_type': 'per_km',
          'price_unit': 'km',
          'features': ['AC', 'GPS Tracked'],
          'location': 'Kochi Airport',
          'status': 1,
          'user': {'id': 4, 'name': 'Suresh Travels', 'is_verified': true},
          'category': {'id': 601, 'name': 'Taxi & Cab', 'type': 6},
          'medias': <dynamic>[],
          'reviews': <dynamic>[],
        },
      });
    }

    if (path.endsWith('/cards/business/52')) {
      return jsonEncode({
        'success': true,
        'data': {
          'id': 52,
          'card_type': 'business',
          'card_type_id': 5,
          'title': 'Aroma Coffee Roasters',
          'business_name': 'Aroma Coffee Roasters',
          'business_type': 'Cafe & Bakery',
          'industry': 'Food & Beverage',
          'description': 'Specialty pour-over coffee & fresh croissants.',
          'location': 'Panampilly Nagar, Kochi',
          'status': 1,
          'items_count': 1,
          'posts_count': 1,
          'items': [
            {
              'id': 901,
              'name': 'Iced Spanish Latte',
              'description': 'Double espresso over condensed milk',
              'price': 240,
              'formatted_price': 'INR 240',
              'category': 'Beverages',
              'is_available': true,
            },
          ],
          'posts': [
            {
              'id': 801,
              'title': 'Morning Croissant Combo',
              'description': 'Free cookie with every flat white before 11 AM',
              'post_type': 'offer',
              'badge_text': '20% OFF',
              'is_active': true,
            },
          ],
          'user': {'id': 5, 'name': 'Aroma Store', 'is_verified': true},
          'category': {'id': 501, 'name': 'Cafes', 'type': 5},
          'medias': <dynamic>[],
          'reviews': <dynamic>[],
        },
      });
    }

    if (path.endsWith('/cards/jobs')) {
      return jsonEncode({
        'success': true,
        'data': [
          {
            'id': 53,
            'card_type': 'job',
            'card_type_id': 3,
            'title': 'Senior Flutter Engineer',
            'job_type': 'full_time',
            'salary_min': 40000,
            'salary_max': 70000,
            'vacancies': 2,
            'skills_required': ['Flutter', 'Dart'],
            'location': 'Kochi',
            'status': 1,
            'user': {'id': 6, 'name': 'TechNova Labs'},
          },
        ],
        'meta': {'current_page': 1, 'last_page': 1, 'total': 1, 'has_more': false},
      });
    }

    if (path.endsWith('/cards/freelancers')) {
      return jsonEncode({
        'success': true,
        'data': [
          {
            'id': 54,
            'card_type': 'freelancer',
            'card_type_id': 4,
            'title': 'UI/UX Product Designer',
            'expertise_level': 'senior',
            'rate_type': 'hourly',
            'rate_min': 900,
            'is_remote': true,
            'skills': ['Figma', 'Flutter'],
            'location': 'Kochi',
            'status': 1,
            'user': {'id': 7, 'name': 'Meera Nair', 'rating': 4.9, 'reviews_count': 4},
          },
        ],
        'meta': {'current_page': 1, 'last_page': 1, 'total': 1, 'has_more': false},
      });
    }

    if (path.endsWith('/cards/businesses')) {
      return jsonEncode({
        'success': true,
        'data': [
          {
            'id': 52,
            'card_type': 'business',
            'card_type_id': 5,
            'title': 'Aroma Coffee Roasters',
            'business_name': 'Aroma Coffee Roasters',
            'business_type': 'Cafe & Bakery',
            'items_count': 5,
            'location': 'Kochi',
            'status': 1,
            'user': {'id': 5, 'name': 'Aroma Store', 'is_verified': true},
          },
        ],
        'meta': {'current_page': 1, 'last_page': 1, 'total': 1, 'has_more': false},
      });
    }

    if (path.endsWith('/saved-cards/toggle')) {
      return jsonEncode({'success': true, 'data': {'saved': true}});
    }

    if (path.endsWith('/saved-cards')) {
      final ct = url.queryParameters['card_type'];
      final items = <Map<String, dynamic>>[
        if (ct == null || ct == 'all' || ct == '1')
          {
            'id': 10,
            'card_type': 'live_work',
            'card_type_id': 1,
            'title': 'Emergency Plumber',
            'price': 500,
            'status': 1,
            'user': {'id': 2, 'name': 'Ravi'},
          },
        if (ct == null || ct == 'all' || ct == '6')
          {
            'id': 51,
            'card_type': 'transport',
            'card_type_id': 6,
            'title': 'Airport Sedan Pickup',
            'transport_type': 'passenger',
            'vehicle_make': 'Toyota',
            'vehicle_model': 'Etios',
            'passenger_capacity': 4,
            'price': 18,
            'price_type': 'per_km',
            'status': 1,
            'user': {'id': 4, 'name': 'Suresh Travels'},
          },
      ];
      return jsonEncode({'success': true, 'data': items});
    }

    if (path.endsWith('/my-cards') && method == 'GET') {
      return jsonEncode({'success': true, 'data': config.myCardsFixture});
    }

    if (path.endsWith('/my-cards/transport') && method == 'POST') {
      return jsonEncode({
        'success': true,
        'data': {
          'id': 99,
          'card_type': 'transport',
          'card_type_id': 6,
          'title': 'City Cab Innova',
          'vehicle_make': 'Toyota',
          'vehicle_model': 'Innova',
          'passenger_capacity': 7,
          'price': 25,
          'price_type': 'per_km',
          'status': 1,
        },
      });
    }

    if (path.endsWith('/conversations/88/messages')) {
      return jsonEncode({
        'success': true,
        'data': [
          {
            'id': 501,
            'conversation_id': 88,
            'sender_id': 4,
            'is_from_me': false,
            'body': 'Referenced Transport: Airport Sedan Pickup',
            'type': 'work_card',
            'meta': {
              'card_type': 'transport',
              'card_id': 51,
              'badge': 'Transport',
              'title': 'Airport Sedan Pickup',
              'subtitle': 'Taxi & Cab · Toyota Etios · 4 Seats',
              'budget': '₹18 / km',
            },
            'created_at': DateTime.now().toIso8601String(),
          },
        ],
        'meta': {
          'current_page': 1,
          'last_page': 1,
          'total': 1,
          'has_more': false,
          'is_blocked': false,
          'allows_messages': true,
        },
      });
    }

    return jsonEncode({'success': true, 'data': {}});
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

void main() {
  late _MockMultiTypeHttpOverrides mockHttp;

  setUp(() async {
    mockHttp = _MockMultiTypeHttpOverrides();
    HttpOverrides.global = mockHttp;
    SharedPreferences.setMockInitialValues({});
    await StorageService.reloadForTest();
    LiveWorkService.clearCategoryCache();
    PresenceService.currentLatitude = 9.9312;
    PresenceService.currentLongitude = 76.2673;
    PresenceService.currentPlaceName = 'Kochi';
  });

  tearDown(() {
    HttpOverrides.global = null;
  });

  test('CardType resolves all 6 types and enforces role-based allowedCardTypes', () {
    expect(CardType.discoverOrder, [
      CardType.liveWork,
      CardType.service,
      CardType.transport,
      CardType.job,
      CardType.freelancer,
      CardType.business,
    ]);

    expect(CardType.tryParse(6), CardType.transport);
    expect(CardType.tryParse('live-work'), CardType.liveWork);
    expect(CardType.tryParse('Job Offer'), CardType.job);

    expect(CardType.allowedForAccountType('normal'), [CardType.liveWork]);
    expect(
      CardType.allowedForAccountType('freelancer'),
      [CardType.liveWork, CardType.service, CardType.transport, CardType.freelancer],
    );
    expect(
      CardType.allowedForAccountType('business'),
      [CardType.liveWork, CardType.job, CardType.business],
    );
  });

  test('LiveWorkCardModel parses all 6 types stored fields cleanly', () {
    final transport = LiveWorkCardModel.fromJson({
      'id': 51,
      'card_type': 'transport',
      'card_type_id': 6,
      'title': 'Mini Truck Delivery',
      'transport_type': 'cargo',
      'vehicle_make': 'Tata',
      'vehicle_model': 'Ace',
      'cargo_size': '1.5 Ton',
      'price': 35,
      'price_type': 'per_km',
      'features': ['Closed Body'],
    });
    expect(transport.resolvedCardType, CardType.transport);
    expect(transport.isTransportCargo, isTrue);
    expect(transport.displayVehicleLabel, 'Tata Ace');
    expect(transport.displayCapacity, '1.5 Ton');
    expect(transport.displayTags, ['Closed Body']);

    final business = LiveWorkCardModel.fromJson({
      'id': 52,
      'card_type': 'business',
      'card_type_id': 5,
      'business_name': 'Aroma Cafe',
      'business_type': 'Cafe',
      'items_count': 4,
      'posts_count': 2,
      'items': [
        {'id': 1, 'name': 'Latte', 'price': 200},
      ],
      'posts': [
        {'id': 2, 'title': 'Weekend Offer', 'description': '10% off'},
      ],
    });
    expect(business.resolvedCardType, CardType.business);
    expect(business.title, 'Aroma Cafe');
    expect(business.businessItems.length, 1);
    expect(business.businessPosts.length, 1);
  });

  testWidgets(
    'DiscoverScreen switches card types via top pills & horizontal swipe and bookmarks Transport with card_type=6',
    (tester) async {
      await StorageService.saveToken('test-token');
      await StorageService.saveUser({'id': 1, 'name': 'Tester', 'account_type': 'normal'});

      await tester.pumpWidget(
        const MaterialApp(home: DiscoverScreen()),
      );
      await tester.pumpAndSettle();

      // Priority #1 Live Work loads initially (no Urgent badge even if legacy payload sets is_urgent)
      expect(find.text('Emergency Plumber'), findsOneWidget);
      expect(find.text('URGENT'), findsNothing);

      // Swipe left inside PageView -> Services
      await tester.drag(find.byType(PageView), const Offset(-450, 0));
      await tester.pumpAndSettle();
      expect(find.text('Home AC Servicing'), findsOneWidget);

      // Swipe left again -> Transport
      await tester.drag(find.byType(PageView), const Offset(-450, 0));
      await tester.pumpAndSettle();
      expect(find.text('Airport Sedan Pickup'), findsOneWidget);
      expect(find.textContaining('Toyota Etios'), findsOneWidget);

      // Bookmarking Transport must send card_type: 6
      final favBtn = find.byIcon(Icons.favorite_border_rounded).first;
      await tester.ensureVisible(favBtn);
      await tester.tap(favBtn);
      await tester.pumpAndSettle();

      final toggleCall = mockHttp.calls.lastWhere((c) => c.url.path.endsWith('/saved-cards/toggle'));
      final toggleJson = jsonDecode(toggleCall.body) as Map<String, dynamic>;
      expect(toggleJson['card_type'], 6);
      expect(toggleJson['card_id'], 51);

      // Dismiss Saved to Favorites dialog before swiping to remaining Discover tabs
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      // Swipe through Jobs, Freelancers, and Businesses -> verify all render top-banner cards cleanly
      await tester.drag(find.byType(PageView), const Offset(-450, 0));
      await tester.pumpAndSettle();
      expect(find.text('Senior Flutter Engineer'), findsOneWidget);

      await tester.drag(find.byType(PageView), const Offset(-450, 0));
      await tester.pumpAndSettle();
      expect(find.text('UI/UX Product Designer'), findsOneWidget);

      await tester.drag(find.byType(PageView), const Offset(-450, 0));
      await tester.pumpAndSettle();
      expect(find.text('Aroma Coffee Roasters'), findsOneWidget);
    },
  );

  testWidgets(
    'CardDetailScreen renders Transport specs and 4-tab Business Storefront (Overview, Menu & Items, Offers, Reviews)',
    (tester) async {
      final transportCard = LiveWorkCardModel(
        id: 51,
        title: 'Airport Sedan Pickup',
        cardType: 'transport',
        cardTypeId: 6,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: CardDetailScreen(card: transportCard, cardType: 'transport'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('USAGE TYPE'), findsOneWidget);
      expect(find.text('VEHICLE'), findsWidgets);
      expect(find.text('Toyota Etios'), findsWidgets);

      final businessCard = LiveWorkCardModel(
        id: 52,
        title: 'Aroma Coffee Roasters',
        cardType: 'business',
        cardTypeId: 5,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: CardDetailScreen(
            key: const ValueKey('business-detail'),
            card: businessCard,
            cardType: 'business',
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Overview'), findsOneWidget);
      expect(find.text('Menu & Items (1)'), findsOneWidget);
      expect(find.text('Offers (1)'), findsOneWidget);

      await tester.ensureVisible(find.text('Menu & Items (1)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Menu & Items (1)'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Iced Spanish Latte'));
      await tester.pumpAndSettle();
      expect(find.text('Iced Spanish Latte'), findsOneWidget);

      await tester.ensureVisible(find.text('Offers (1)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Offers (1)'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Morning Croissant Combo'));
      await tester.pumpAndSettle();
      expect(find.text('Morning Croissant Combo'), findsOneWidget);
    },
  );

  testWidgets(
    'MyCardsScreen enforces Freelancer role tabs and switches Create modal from Live Work to Transport',
    (tester) async {
      await StorageService.saveToken('test-token');
      await StorageService.saveUser({'id': 7, 'name': 'Freelancer User', 'account_type': 'freelancer'});
      mockHttp.myCardsFixture = [
        {
          'id': 1,
          'card_type': 'live_work',
          'card_type_id': 1,
          'title': 'Quick Fix',
          'status': 1,
        },
        {
          'id': 2,
          'card_type': 'business',
          'card_type_id': 5,
          'business_name': 'Hidden Store',
          'status': 1,
        },
      ];

      // Note: Freelancer role tabs only include Live Work, Service, Transport, Freelancer
      mockHttp.myCardsFixture = [mockHttp.myCardsFixture.first];

      await tester.pumpWidget(const MaterialApp(home: MyCardsScreen()));
      await tester.pumpAndSettle();

      expect(find.textContaining('Service'), findsWidgets);
      expect(find.textContaining('Transport'), findsWidgets);
      expect(find.textContaining('Freelancer'), findsWidgets);
      expect(find.textContaining('Business 0'), findsNothing);

      // Open Create Card modal -> starts in Live Work mode without Mark as Urgent toggle
      await tester.tap(find.text('Create Card'));
      await tester.pumpAndSettle();
      expect(find.text('Create Live Work Card'), findsOneWidget);
      expect(find.text('Enter your task title'), findsOneWidget);
      expect(find.text('Mark as Urgent'), findsNothing);

      // Switch inside Create modal to Transport
      await tester.tap(find.text('Transport').last);
      await tester.pumpAndSettle();
      expect(find.text('Create Transport Card'), findsOneWidget);
      expect(find.text('VEHICLE MAKE *'), findsOneWidget);
      expect(find.text('VEHICLE MODEL *'), findsOneWidget);

      // Fill required Transport fields & pick Transport category (type=6)
      await tester.enterText(find.byType(TextField).at(0), 'City Cab Innova');
      await tester.tap(find.text('Choose one').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Taxi & Cab'));
      await tester.pumpAndSettle();

      // Fill Vehicle Make, Model, Price, Description
      final makeField = find.widgetWithText(TextField, 'e.g. Toyota, Tata');
      await tester.ensureVisible(makeField);
      await tester.enterText(makeField, 'Toyota');

      final modelField = find.widgetWithText(TextField, 'e.g. Innova, Ace');
      await tester.ensureVisible(modelField);
      await tester.enterText(modelField, 'Innova');

      final priceField = find.widgetWithText(TextField, 'e.g. 24');
      await tester.ensureVisible(priceField);
      await tester.enterText(priceField, '25');

      final descField = find.widgetWithText(
        TextField,
        'Describe exactly what needs to be done. More details = better matches.',
      );
      await tester.ensureVisible(descField);
      await tester.enterText(descField, 'Comfortable AC 7-seater cab');

      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();

      final publishBtn = find.text('Publish Card');
      await tester.ensureVisible(publishBtn);
      await tester.pumpAndSettle();
      await tester.tap(publishBtn);
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 3));

      final createCall = mockHttp.calls.where(
        (c) => c.method == 'POST' && c.url.path.endsWith('/my-cards/transport'),
      );
      expect(createCall, isNotEmpty);
      final sent = jsonDecode(createCall.first.body) as Map<String, dynamic>;
      expect(sent['vehicle_make'], 'Toyota');
      expect(sent['vehicle_model'], 'Innova');
      expect(sent['passenger_capacity'], 4);
      expect(sent['price_type'], 'per_km');
      expect(sent['category_id'], 601);
    },
  );

  testWidgets(
    'SavedCardsScreen fetches card_type=all, filters Transport (card_type=6), and removes bookmark with card_type=6',
    (tester) async {
      await StorageService.saveToken('test-token');
      await StorageService.saveUser({'id': 1, 'name': 'Tester', 'account_type': 'normal'});

      await tester.pumpWidget(const MaterialApp(home: SavedCardsScreen()));
      await tester.pumpAndSettle();

      expect(find.text('Emergency Plumber'), findsOneWidget);
      expect(find.text('Airport Sedan Pickup'), findsOneWidget);

      await tester.tap(find.text('Transport').first);
      await tester.pumpAndSettle();

      expect(find.text('Emergency Plumber'), findsNothing);
      expect(find.text('Airport Sedan Pickup'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.bookmark_remove_rounded).first);
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 3));

      final toggleCall = mockHttp.calls.lastWhere((c) => c.url.path.endsWith('/saved-cards/toggle'));
      final sent = jsonDecode(toggleCall.body) as Map<String, dynamic>;
      expect(sent['card_type'], 6);
      expect(sent['card_id'], 51);
    },
  );

  testWidgets(
    'ChatDetailScreen renders Transport card reference badge and View Transport CTA from history meta',
    (tester) async {
      await StorageService.saveToken('test-token');
      await StorageService.saveUser({'id': 1, 'name': 'Tester', 'account_type': 'normal'});

      await tester.pumpWidget(
        const MaterialApp(
          home: ChatDetailScreen(
            conversationId: 88,
            targetUserId: 4,
            chatData: {'name': 'Suresh Travels'},
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Airport Sedan Pickup'), findsOneWidget);
      expect(find.text('Transport'), findsOneWidget);
      expect(find.text('View Transport'), findsOneWidget);

      // Tear down before periodic timer fires cleanly
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
