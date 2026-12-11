import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:quickmate/card_detail_screen.dart';
import 'package:quickmate/chat_detail_screen.dart';
import 'package:quickmate/core/app_theme.dart';
import 'package:quickmate/core/storage_service.dart';
import 'package:quickmate/discover_screen.dart';
import 'package:quickmate/home_screen.dart';
import 'package:quickmate/services/chat_notification_service.dart';
import 'package:quickmate/services/chat_service.dart';
import 'package:quickmate/services/live_work_service.dart';
import 'package:quickmate/services/presence_service.dart';
import 'package:quickmate/widgets/discover_card_widgets.dart';

class _HomeLayoutMockHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) => _MockHttpClient();
}

class _MockHttpClient implements HttpClient {
  @override
  bool autoUncompress = true;

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async => _MockHttpRequest(url);

  @override
  Future<HttpClientRequest> getUrl(Uri url) => openUrl('GET', url);

  @override
  Future<HttpClientRequest> postUrl(Uri url) => openUrl('POST', url);

  @override
  void close({bool force = false}) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _MockHttpHeaders implements HttpHeaders {
  @override
  void add(String name, Object value, {bool preserveHeaderCase = false}) {}

  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {}

  @override
  void forEach(void Function(String name, List<String> values) action) {}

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
  final Uri url;
  final Completer<HttpClientResponse> _doneCompleter = Completer<HttpClientResponse>();

  _MockHttpRequest(this.url);

  @override
  final HttpHeaders headers = _MockHttpHeaders();

  @override
  void add(List<int> data) {}

  @override
  Future<void> addStream(Stream<List<int>> stream) async => stream.drain<void>();

  @override
  Future<HttpClientResponse> close() async {
    final path = url.path;
    late final String body;

    if (path.endsWith('/home')) {
      body = jsonEncode({
        'success': true,
        'data': {
          'categories': [
            {'id': 1, 'name': 'Plumbing', 'type': 1},
            {'id': 2, 'name': 'Photography', 'type': 1},
            {'id': 3, 'name': 'IT & Software', 'type': 1},
          ],
          'live_works': List.generate(8, (i) => {
            'id': 100 + i,
            'card_type': 'live_work',
            'card_type_id': 1,
            'title': 'Live Task ${i + 1}',
            'price': 500 + i * 100,
            'currency': 'INR',
            'location': 'Thudanganaad',
            'distance_km': 0.1 * (i + 1),
            'status': 1,
            'user': {'id': 10 + i, 'name': 'Worker ${i + 1}', 'is_online': true},
          }),
          'services': List.generate(8, (i) => {
            'id': 200 + i,
            'card_type': 'service',
            'card_type_id': 2,
            'title': 'Service Item ${i + 1}',
            'description': i.isEven ? 'Full home maintenance service with tools' : null,
            'price': 1000 + i * 200,
            'currency': 'INR',
            'price_unit': 'Service',
            'available_days': i.isEven ? 'Monday - Saturday' : null,
            'available_timing': i.isEven ? '9:00 AM - 6:00 PM' : null,
            'location': 'Thudanganaad',
            'status': 1,
            'category': {'id': 20 + i, 'name': i.isEven ? 'Home Tutoring' : 'Others', 'type': 2},
            'user': {'id': 30 + i, 'name': 'Provider ${i + 1}', 'is_online': true},
          }),
          'transports': List.generate(8, (i) => {
            'id': 300 + i,
            'card_type': 'transport',
            'card_type_id': 6,
            'title': 'Transport ${i + 1}',
            'transport_type': 'passenger',
            'vehicle_make': 'Toyota',
            'vehicle_model': 'Etios',
            'passenger_capacity': 4,
            'features': i.isEven ? ['AC', 'GPS', 'Luggage Carrier'] : [],
            'price': 15,
            'price_type': 'per_km',
            'location': 'Thudanganaad',
            'rating': i == 0 ? 4.8 : 0.0,
            'reviews_count': i == 0 ? 12 : 0,
            'status': 1,
            'user': {'id': 40 + i, 'name': 'Driver ${i + 1}', 'is_online': true, 'is_verified': i == 0},
          }),
          'jobs': List.generate(8, (i) => {
            'id': 400 + i,
            'card_type': 'job',
            'card_type_id': 3,
            'title': 'Job Opening ${i + 1}',
            'job_type': 'full_time',
            'salary_min': 25000,
            'salary_max': 45000,
            'vacancies': 2,
            'experience_required': i.isEven ? '2-4 yrs' : null,
            'education_required': i.isEven ? 'B.Tech / Graduate' : null,
            'skills_required': i.isEven ? ['Flutter', 'Dart', 'REST API'] : [],
            'location': 'Thudanganaad',
            'status': 1,
            'user': {'id': 50 + i, 'name': 'Employer ${i + 1}'},
          }),
          'freelancers': List.generate(8, (i) => {
            'id': 500 + i,
            'card_type': 'freelancer',
            'card_type_id': 4,
            'title': 'Freelancer Role ${i + 1}',
            'expertise_level': 'mid',
            'rate_type': 'hourly',
            'rate_min': 500,
            'rate_max': 1500,
            'is_remote': i.isEven,
            'skills': i.isEven ? ['Flutter', 'Laravel', 'UI/UX'] : ['PHP'],
            'location': 'Thudanganaad',
            'status': 1,
            'user': {'id': 60 + i, 'name': 'Freelancer ${i + 1}'},
          }),
          'businesses': List.generate(8, (i) => {
            'id': 600 + i,
            'card_type': 'business',
            'card_type_id': 5,
            'title': 'Store ${i + 1}',
            'business_name': 'Store ${i + 1}',
            'business_type': 'Retail Store',
            'working_hours_display': i.isEven ? 'Mon-Sat 9 AM - 8 PM' : null,
            'items_count': i.isEven ? 12 : 0,
            'description': i.isEven ? 'Freshly roasted coffee and daily essentials' : null,
            'location': 'Thudanganaad',
            'status': 1,
            'user': {'id': 70 + i, 'name': 'Owner ${i + 1}'},
          }),
        },
      });
    } else if (path.endsWith('/cards/live-works')) {
      body = jsonEncode({
        'success': true,
        'data': {'data': [], 'current_page': 1, 'last_page': 1, 'total': 0},
      });
    } else if (path.endsWith('/categories')) {
      body = jsonEncode({'success': true, 'data': []});
    } else if (path.endsWith('/conversations')) {
      body = jsonEncode({'success': true, 'data': {'id': 99, 'conversation_id': 99}});
    } else if (path.endsWith('/messages')) {
      body = jsonEncode({
        'success': true,
        'data': <dynamic>[],
        'meta': {'current_page': 1, 'last_page': 1, 'total': 0, 'has_more': false},
      });
    } else {
      body = jsonEncode({'success': true, 'data': <String, dynamic>{}});
    }

    final response = _MockHttpResponse(200, body);
    if (!_doneCompleter.isCompleted) {
      _doneCompleter.complete(response);
    }
    return response;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    LiveWorkService.clearCategoryCache();
    ChatService.resetUnreadCount();
    ChatNotificationService.stopListening();
    PresenceService.stopPeriodicPing();

    HttpOverrides.global = _HomeLayoutMockHttpOverrides();
    SharedPreferences.setMockInitialValues({});
    await StorageService.init();
    await StorageService.clearSession();
  });

  tearDown(() {
    HttpOverrides.global = null;
    LiveWorkService.clearCategoryCache();
    ChatService.resetUnreadCount();
    ChatNotificationService.stopListening();
    PresenceService.stopPeriodicPing();
  });

  testWidgets('HomeScreen removes Popular Categories, adds View All to Nearest Live Works, caps 6 items, and enforces identical card heights', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const HomeScreen(),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 200));

    // 1. Popular Categories and its category chips are removed
    expect(find.text('Popular Categories'), findsNothing);
    expect(find.text('Photography'), findsNothing);
    expect(find.text('IT & Software'), findsNothing);

    // 2. Nearest Live Works header has View All on its right side
    final nearestHeader = find.text('Nearest Live Works');
    expect(nearestHeader, findsOneWidget);
    final headerRow = find.ancestor(of: nearestHeader, matching: find.byType(Row)).first;
    final liveWorksViewAll = find.descendant(of: headerRow, matching: find.text('View All'));
    expect(liveWorksViewAll, findsOneWidget);
    expect(
      tester.getCenter(liveWorksViewAll).dx,
      greaterThan(tester.getCenter(nearestHeader).dx),
    );

    // 3. Nearest Live Works grid shows 6 items (capped from 8), and null-image box spans full card width
    expect(find.text('Live Task 1'), findsOneWidget);
    expect(find.text('Live Task 6'), findsOneWidget);
    expect(find.text('Live Task 7'), findsNothing);

    final liveGrid = find.byType(GridView).first;
    final firstLiveTile = find.ancestor(of: find.text('Live Task 1'), matching: find.byType(GestureDetector)).first;
    final firstTileWidth = tester.getSize(firstLiveTile).width;
    final fallbackIcons = find.descendant(of: liveGrid, matching: find.byIcon(Icons.work_outline));
    expect(fallbackIcons, findsNWidgets(6));
    final firstBannerBox = find.ancestor(of: fallbackIcons.first, matching: find.byType(Container)).first;
    expect(tester.getSize(firstBannerBox).width, closeTo(firstTileWidth, 2.0));

    // 4. Service cards in horizontal carousel have identical heights & allow swiping right through 6 items
    final service1 = find.byType(DiscoverServiceCard).at(0);
    final service2 = find.byType(DiscoverServiceCard).at(1);
    await tester.ensureVisible(service1);
    await tester.pump();
    expect(tester.getSize(service1).height, equals(tester.getSize(service2).height));

    final servicesListFinder = find.ancestor(of: service1, matching: find.byType(ListView)).first;
    final serviceListWidget = tester.widget<ListView>(servicesListFinder);
    expect(serviceListWidget.scrollDirection, Axis.horizontal);
    expect(serviceListWidget.semanticChildCount, 6);

    // Swipe horizontally (drag left to scroll right) to reach Service Item 6, never Service Item 7
    await tester.drag(servicesListFinder, const Offset(-900, 0));
    await tester.pump();
    await tester.drag(servicesListFinder, const Offset(-900, 0));
    await tester.pump();
    expect(find.text('Service Item 6'), findsOneWidget);
    expect(find.text('Service Item 7'), findsNothing);

    // 5. Verify identical card heights & top-banner layout for Service, Transport, Job, Freelancer, and Business sections
    for (final cardTypeWidget in [
      DiscoverServiceCard,
      DiscoverTransportCard,
      DiscoverJobCard,
      DiscoverFreelancerCard,
      DiscoverBusinessCard,
    ]) {
      final firstCard = find.byType(cardTypeWidget).first;
      await tester.ensureVisible(firstCard);
      await tester.pump();
      final cards = find.byType(cardTypeWidget);
      expect(cards, findsAtLeastNWidgets(2), reason: 'Expected >=2 $cardTypeWidget visible');
      final h0 = tester.getSize(cards.at(0)).height;
      final h1 = tester.getSize(cards.at(1)).height;
      expect(h0, equals(h1), reason: '$cardTypeWidget cards should have identical heights');

      // Verify top image banner sits flush at the top edge and spans full card width like Live Work tiles
      final mediaClip = find.descendant(of: cards.at(0), matching: find.byType(ClipRRect)).first;
      final clipWidget = tester.widget<ClipRRect>(mediaClip);
      expect(
        clipWidget.borderRadius,
        const BorderRadius.vertical(top: Radius.circular(20)),
        reason: '$cardTypeWidget should use top-rounded banner like Live Work cards',
      );
      final mediaRect = tester.getRect(mediaClip);
      final cardRect = tester.getRect(cards.at(0));
      expect(mediaRect.top - cardRect.top, closeTo(1.0, 2.0));
      expect(mediaRect.width, closeTo(cardRect.width, 3.0));

      if (cardTypeWidget == DiscoverTransportCard) {
        expect(find.descendant(of: cards.at(0), matching: find.text('Driver 1')), findsOneWidget);
        expect(find.descendant(of: cards.at(0), matching: find.text(' 4.8 (12)')), findsOneWidget);
        expect(find.descendant(of: cards.at(1), matching: find.text('Driver 2')), findsOneWidget);
        expect(find.descendant(of: cards.at(1), matching: find.text(' 0.0 (0)')), findsOneWidget);
      }

      final listFinder = find.ancestor(of: cards.first, matching: find.byType(ListView)).first;
      final lv = tester.widget<ListView>(listFinder);
      expect(lv.scrollDirection, Axis.horizontal);
      expect(lv.semanticChildCount, 6);
    }

    // 6. Tapping View All on Nearest Live Works navigates to Discover tab
    await tester.ensureVisible(liveWorksViewAll);
    await tester.pump();
    await tester.tap(liveWorksViewAll);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(DiscoverScreen), findsOneWidget);

    PresenceService.stopPeriodicPing();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('HomeScreen Chat buttons work for Service, Transport, Job, Freelancer, and Business cards', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    // Guest user sees login-required modal when tapping Chat on Home card
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const HomeScreen(),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 200));

    final guestServiceCard = find.byType(DiscoverServiceCard).first;
    await tester.ensureVisible(guestServiceCard);
    await tester.pump();
    final guestChatBtn = find.descendant(of: guestServiceCard, matching: find.text('Chat'));
    await tester.ensureVisible(guestChatBtn);
    await tester.tap(guestChatBtn);
    await tester.pumpAndSettle();
    expect(find.text('Please sign in to start a chat with this provider.'), findsOneWidget);

    // Dismiss login modal
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    // Logged-in user opens ChatDetailScreen from every Home preview card type
    await StorageService.saveToken('test-token');
    await StorageService.saveUser({'id': 1, 'name': 'Tester', 'account_type': 'normal', 'role_selected': true});

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const HomeScreen(key: ValueKey('logged-in-home')),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 200));

    for (final cardTypeWidget in [
      DiscoverServiceCard,
      DiscoverTransportCard,
      DiscoverJobCard,
      DiscoverFreelancerCard,
      DiscoverBusinessCard,
    ]) {
      final firstCard = find.byType(cardTypeWidget).first;
      await tester.ensureVisible(firstCard);
      await tester.pump();

      final chatLabel = find.descendant(of: firstCard, matching: find.text('Chat'));
      await tester.ensureVisible(chatLabel);
      await tester.pump();
      await tester.tap(chatLabel);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 200));

      expect(
        find.byType(ChatDetailScreen),
        findsOneWidget,
        reason: 'Chat button on $cardTypeWidget in HomeScreen should open ChatDetailScreen',
      );
      expect(find.byType(CardDetailScreen), findsNothing);

      await tester.tap(find.byIcon(Icons.chevron_left_rounded).first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 100));
    }

    PresenceService.stopPeriodicPing();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
