import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:quickmate/core/app_theme.dart';
import 'package:quickmate/core/storage_service.dart';
import 'package:quickmate/discover_screen.dart';
import 'package:quickmate/home_screen.dart';
import 'package:quickmate/services/chat_notification_service.dart';
import 'package:quickmate/services/chat_service.dart';
import 'package:quickmate/services/live_work_service.dart';
import 'package:quickmate/services/presence_service.dart';

class _FeedMockHttpOverrides extends HttpOverrides {
  final List<Uri> requests = [];

  final List<Map<String, dynamic>> categories = [
    {'id': 1, 'name': 'Plumbing', 'type': 1},
    {'id': 2, 'name': 'Electrical', 'type': 1},
  ];

  final List<Map<String, dynamic>> cards = [
    {
      'id': 101,
      'title': 'Emergency Plumber Near You',
      'description': 'Fast pipe repair',
      'price': 500,
      'price_type': 'fixed',
      'currency': 'INR',
      'location': 'Thudanganaad',
      'latitude': 9.88,
      'longitude': 76.75,
      'distance_km': 0.2,
      'status': 1,
      'rating': 4.8,
      'reviews_count': 3,
      'is_favorite': false,
      'category': {'id': 1, 'name': 'Plumbing', 'type': 1},
      'user': {
        'id': 55,
        'name': 'Raju Worker',
        'is_online': true,
        'last_seen_human': 'Online',
        'rating': 4.8,
        'reviews_count': 3,
        'location': 'Thudanganaad',
        'latitude': 9.88,
        'longitude': 76.75,
      },
      'created_at': '2026-11-29T10:00:00Z',
      'updated_at': '2026-11-29T10:00:00Z',
    },
  ];

  @override
  HttpClient createHttpClient(SecurityContext? context) =>
      _FeedMockHttpClient(this);
}

class _FeedMockHttpClient implements HttpClient {
  final _FeedMockHttpOverrides config;

  _FeedMockHttpClient(this.config);

  @override
  bool autoUncompress = true;

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async {
    config.requests.add(url);
    return _FeedMockHttpRequest(method, url, config);
  }

  @override
  Future<HttpClientRequest> getUrl(Uri url) => openUrl('GET', url);

  @override
  Future<HttpClientRequest> postUrl(Uri url) => openUrl('POST', url);

  @override
  void close({bool force = false}) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FeedMockHttpRequest implements HttpClientRequest {
  @override
  final String method;
  final Uri url;
  final _FeedMockHttpOverrides config;
  final Completer<HttpClientResponse> _doneCompleter =
      Completer<HttpClientResponse>();

  _FeedMockHttpRequest(this.method, this.url, this.config);

  @override
  final HttpHeaders headers = _FeedMockHttpHeaders();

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
  Future<HttpClientResponse> get done => _doneCompleter.future;

  @override
  void add(List<int> data) {}

  @override
  Future<void> addStream(Stream<List<int>> stream) async {
    await stream.drain<void>();
  }

  @override
  Future<HttpClientResponse> close() async {
    final path = url.path;
    late final String body;

    if (path.endsWith('/home')) {
      body = jsonEncode({
        'success': true,
        'data': {
          'categories': config.categories,
          'latest_live_works': config.cards,
          'live_works': config.cards,
          'stats': {'online_users': 2, 'active_cards': 1},
        },
      });
    } else if (path.endsWith('/categories')) {
      body = jsonEncode({
        'success': true,
        'data': config.categories,
      });
    } else if (path.endsWith('/cards/live-works')) {
      body = jsonEncode({
        'success': true,
        'data': {
          'data': config.cards,
          'current_page': 1,
          'last_page': 1,
          'total': config.cards.length,
        },
      });
    } else if (path.endsWith('/user/profile')) {
      body = jsonEncode({
        'success': true,
        'data': {
          'id': 10,
          'name': 'Test User',
          'email': 'test@example.com',
          'show_location': true,
        },
      });
    } else if (path.endsWith('/chat/unread-count')) {
      body = jsonEncode({
        'success': true,
        'data': {'unread_count': 2},
      });
    } else {
      body = jsonEncode({
        'success': true,
        'data': <String, dynamic>{},
      });
    }

    final response = _FeedMockHttpResponse(200, body);
    if (!_doneCompleter.isCompleted) {
      _doneCompleter.complete(response);
    }
    return response;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FeedMockHttpHeaders implements HttpHeaders {
  @override
  void add(String name, Object value, {bool preserveHeaderCase = false}) {}

  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {}

  @override
  void forEach(void Function(String name, List<String> values) action) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FeedMockHttpResponse extends Stream<List<int>>
    implements HttpClientResponse {
  @override
  final int statusCode;
  final List<int> _bytes;

  _FeedMockHttpResponse(this.statusCode, String body)
      : _bytes = utf8.encode(body);

  @override
  int get contentLength => _bytes.length;

  @override
  HttpClientResponseCompressionState get compressionState =>
      HttpClientResponseCompressionState.notCompressed;

  @override
  final HttpHeaders headers = _FeedMockHttpHeaders();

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
  TestWidgetsFlutterBinding.ensureInitialized();

  late _FeedMockHttpOverrides mockHttp;

  setUp(() async {
    LiveWorkService.clearCategoryCache();
    ChatService.resetUnreadCount();
    ChatNotificationService.stopListening();
    PresenceService.stopPeriodicPing();

    mockHttp = _FeedMockHttpOverrides();
    HttpOverrides.global = mockHttp;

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

  test('LiveWorkService.fetchHomeData sends live_works_only=1 and coordinates',
      () async {
    final result = await LiveWorkService.fetchHomeData(
      lat: 9.88,
      lng: 76.75,
    );

    final homeRequests =
        mockHttp.requests.where((u) => u.path.endsWith('/home')).toList();
    expect(homeRequests, hasLength(1));
    expect(homeRequests.first.queryParameters['live_works_only'], equals('1'));
    expect(homeRequests.first.queryParameters['lat'], equals('9.88'));
    expect(homeRequests.first.queryParameters['lng'], equals('76.75'));
    expect(result, isA<Map<String, dynamic>>());
    expect(result['live_works'], isNotEmpty);
  });

  test(
      'LiveWorkService.fetchCategories caches in memory and respects forceRefresh and clearCategoryCache',
      () async {
    final first = await LiveWorkService.fetchCategories();
    expect(first, hasLength(2));
    expect(
      mockHttp.requests.where((u) => u.path.endsWith('/categories')),
      hasLength(1),
    );

    final second = await LiveWorkService.fetchCategories();
    expect(second, hasLength(2));
    expect(
      mockHttp.requests.where((u) => u.path.endsWith('/categories')),
      hasLength(1),
    );

    final forced = await LiveWorkService.fetchCategories(forceRefresh: true);
    expect(forced, hasLength(2));
    expect(
      mockHttp.requests.where((u) => u.path.endsWith('/categories')),
      hasLength(2),
    );

    LiveWorkService.clearCategoryCache();
    final afterClear = await LiveWorkService.fetchCategories();
    expect(afterClear, hasLength(2));
    expect(
      mockHttp.requests.where((u) => u.path.endsWith('/categories')),
      hasLength(3),
    );
  });

  testWidgets(
      'HomeScreen lazy-loads only Home tab on startup and renders cards from /home',
      (WidgetTester tester) async {
    await StorageService.saveToken('mock-token');
    await StorageService.saveGuestLocation(9.88, 76.75, 'Thudanganaad');
    PresenceService.restoreCachedLocation();

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const HomeScreen(),
      ),
    );

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));

    final requestedPaths = mockHttp.requests.map((u) => u.path).toList();
    expect(requestedPaths.any((p) => p.endsWith('/home')), isTrue);
    expect(requestedPaths.any((p) => p.endsWith('/cards/live-works')), isFalse);
    expect(requestedPaths.any((p) => p.endsWith('/my-cards')), isFalse);
    expect(requestedPaths.any((p) => p.endsWith('/map/cards')), isFalse);

    expect(find.text('Emergency Plumber Near You'), findsOneWidget);
    expect(find.text('Popular Categories'), findsNothing);
    expect(find.text('Nearest Live Works'), findsOneWidget);
    expect(find.text('View All'), findsOneWidget);
    expect(find.text('• Plumbing'), findsOneWidget);

    PresenceService.stopPeriodicPing();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets(
      'DiscoverScreen fetches categories and cards concurrently and renders Live Work card',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const Scaffold(
          body: DiscoverScreen(),
        ),
      ),
    );

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));

    final requestedPaths = mockHttp.requests.map((u) => u.path).toList();
    expect(requestedPaths.any((p) => p.endsWith('/categories')), isTrue);
    expect(requestedPaths.any((p) => p.endsWith('/cards/live-works')), isTrue);
    expect(find.text('Emergency Plumber Near You'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
