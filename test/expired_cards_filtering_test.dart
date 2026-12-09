import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:quickmate/card_detail_screen.dart';
import 'package:quickmate/core/app_theme.dart';
import 'package:quickmate/core/storage_service.dart';
import 'package:quickmate/discover_screen.dart';
import 'package:quickmate/home_screen.dart';
import 'package:quickmate/map_view_screen.dart';
import 'package:quickmate/models/live_work_card_model.dart';
import 'package:quickmate/my_cards_screen.dart';
import 'package:quickmate/screens/saved_cards_screen.dart';
import 'package:quickmate/services/chat_notification_service.dart';
import 'package:quickmate/services/chat_service.dart';
import 'package:quickmate/services/live_work_service.dart';
import 'package:quickmate/services/presence_service.dart';

class _ExpiryMockHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) => _ExpiryMockHttpClient();
}

class _ExpiryMockHttpClient implements HttpClient {
  @override
  bool autoUncompress = true;

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async {
    return _ExpiryMockHttpRequest(method, url);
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

class _ExpiryMockHttpHeaders implements HttpHeaders {
  @override
  void add(String name, Object value, {bool preserveHeaderCase = false}) {}

  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {}

  @override
  void forEach(void Function(String name, List<String> values) action) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _ExpiryMockHttpRequest implements HttpClientRequest {
  @override
  final String method;
  final Uri url;
  final Completer<HttpClientResponse> _doneCompleter = Completer<HttpClientResponse>();

  _ExpiryMockHttpRequest(this.method, this.url);

  @override
  final HttpHeaders headers = _ExpiryMockHttpHeaders();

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
    final pastIso = DateTime.now().subtract(const Duration(hours: 2)).toIso8601String();
    final futureIso = DateTime.now().add(const Duration(hours: 12)).toIso8601String();

    final mixedCards = [
      {
        'id': 1,
        'title': 'Active Plumber Card',
        'price': 500,
        'price_type': 'fixed',
        'currency': 'INR',
        'status': 1,
        'expires_at': futureIso,
        'is_expired': false,
        'availability': '12 hours',
        'expiry_hours': 12,
        'category': {'id': 1, 'name': 'Plumbing', 'type': 1},
        'user': {'id': 10, 'name': 'Raju Active', 'show_location': true},
      },
      {
        'id': 2,
        'title': 'Overdue Past Timestamp Card',
        'price': 400,
        'price_type': 'fixed',
        'currency': 'INR',
        'status': 1,
        'expires_at': pastIso,
        'is_expired': false,
        'category': {'id': 1, 'name': 'Plumbing', 'type': 1},
        'user': {'id': 11, 'name': 'Overdue Owner', 'show_location': true},
      },
      {
        'id': 3,
        'title': 'Status 3 Expired Card',
        'price': 300,
        'price_type': 'fixed',
        'currency': 'INR',
        'status': 3,
        'expires_at': futureIso,
        'is_expired': true,
        'category': {'id': 1, 'name': 'Plumbing', 'type': 1},
        'user': {'id': 12, 'name': 'Status3 Owner', 'show_location': true},
      },
    ];

    late final HttpClientResponse response;
    if (path.endsWith('/home')) {
      response = _ExpiryMockHttpResponse(
        200,
        jsonEncode({
          'success': true,
          'data': {
            'categories': [
              {'id': 1, 'name': 'Plumbing', 'type': 1},
            ],
            'live_works': mixedCards,
            'stats': {'online_users': 1, 'active_cards': 1},
          },
        }),
      );
    } else if (path.endsWith('/cards/live-works')) {
      response = _ExpiryMockHttpResponse(
        200,
        jsonEncode({
          'success': true,
          'data': mixedCards,
          'meta': {'current_page': 1, 'last_page': 1, 'total': 1},
        }),
      );
    } else if (path.endsWith('/saved-cards')) {
      response = _ExpiryMockHttpResponse(
        200,
        jsonEncode({
          'success': true,
          'data': mixedCards,
        }),
      );
    } else if (path.endsWith('/my-cards')) {
      response = _ExpiryMockHttpResponse(
        200,
        jsonEncode({
          'success': true,
          'data': mixedCards,
        }),
      );
    } else if (path.endsWith('/categories')) {
      response = _ExpiryMockHttpResponse(
        200,
        jsonEncode({
          'success': true,
          'data': [
            {'id': 1, 'name': 'Plumbing', 'type': 1},
          ],
        }),
      );
    } else if (path.endsWith('/cards/live-work/2')) {
      response = _ExpiryMockHttpResponse(
        404,
        jsonEncode({'success': false, 'message': 'Card not found.'}),
      );
    } else {
      response = _ExpiryMockHttpResponse(200, jsonEncode({'success': true, 'data': {}}));
    }

    if (!_doneCompleter.isCompleted) {
      _doneCompleter.complete(response);
    }
    return response;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _ExpiryMockHttpResponse extends Stream<List<int>> implements HttpClientResponse {
  @override
  final int statusCode;
  final List<int> _bytes;

  _ExpiryMockHttpResponse(this.statusCode, String body) : _bytes = utf8.encode(body);

  @override
  int get contentLength => _bytes.length;

  @override
  HttpClientResponseCompressionState get compressionState =>
      HttpClientResponseCompressionState.notCompressed;

  @override
  final HttpHeaders headers = _ExpiryMockHttpHeaders();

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

  setUp(() async {
    LiveWorkService.clearCategoryCache();
    PresenceService.stopPeriodicPing();
    ChatNotificationService.stopListening();
    ChatService.resetUnreadCount();
    HttpOverrides.global = _ExpiryMockHttpOverrides();
    SharedPreferences.setMockInitialValues({'auth_token': 'test-token'});
    await StorageService.init();
  });

  tearDown(() {
    ChatNotificationService.stopListening();
    PresenceService.stopPeriodicPing();
    HttpOverrides.global = null;
  });

  test('LiveWorkCardModel detects past expires_at even when status is still 1', () {
    final pastIso = DateTime.now().subtract(const Duration(minutes: 5)).toIso8601String();
    final futureIso = DateTime.now().add(const Duration(hours: 6)).toIso8601String();

    final overdue = LiveWorkCardModel.fromJson({
      'id': 1,
      'title': 'Overdue Card',
      'status': 1,
      'expires_at': pastIso,
    });
    expect(overdue.isExpired, isTrue);
    expect(overdue.isActive, isFalse);
    expect(overdue.isVisiblePublicly, isFalse);
    expect(overdue.formattedExpiresIn, equals('Expired'));

    final active = LiveWorkCardModel.fromJson({
      'id': 2,
      'title': 'Valid Card',
      'status': 1,
      'expires_at': futureIso,
      'availability': '6 hours',
      'expiry_hours': 6,
    });
    expect(active.isExpired, isFalse);
    expect(active.isActive, isTrue);
    expect(active.isVisiblePublicly, isTrue);
    expect(active.expiryHours, equals(6));
  });

  test('MapPinModel.parsePinsList filters out expired pins and overdue nested cards', () {
    final pastIso = DateTime.now().subtract(const Duration(minutes: 10)).toIso8601String();
    final futureIso = DateTime.now().add(const Duration(hours: 4)).toIso8601String();

    final pins = MapPinModel.parsePinsList([
      {
        'id': 1,
        'type': 'multi',
        'latitude': 9.8920,
        'longitude': 76.7190,
        'cards': [
          {
            'id': 10,
            'type': 'live_work',
            'title': 'Fresh Active Work',
            'status': 1,
            'expires_at': futureIso,
            'is_expired': false,
          },
          {
            'id': 11,
            'type': 'live_work',
            'title': 'Overdue Hidden Work',
            'status': 1,
            'expires_at': pastIso,
          },
          {
            'id': 12,
            'type': 'business',
            'title': 'Expired Flag Business',
            'status': 3,
            'is_expired': true,
          },
        ],
        'user': {'id': 20, 'name': 'Test Owner', 'show_location': true},
      },
    ]);

    expect(pins, hasLength(1));
    expect(pins.first.title, equals('Fresh Active Work'));
  });

  testWidgets('Home, Discover, and SavedCards hide overdue and expired cards', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 915));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    // Discover screen hides expired cards
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const DiscoverScreen(),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Active Plumber Card'), findsOneWidget);
    expect(find.text('Overdue Past Timestamp Card'), findsNothing);
    expect(find.text('Status 3 Expired Card'), findsNothing);

    // Home screen hides expired cards
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const HomeScreen(),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Active Plumber Card'), findsOneWidget);
    expect(find.text('Overdue Past Timestamp Card'), findsNothing);
    expect(find.text('Status 3 Expired Card'), findsNothing);

    // SavedCardsScreen hides expired bookmarked cards
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const SavedCardsScreen(),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Active Plumber Card'), findsOneWidget);
    expect(find.text('Overdue Past Timestamp Card'), findsNothing);
    expect(find.text('Status 3 Expired Card'), findsNothing);
  });

  testWidgets('MyCardsScreen enforces 24 hour maximum dropdown', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 915));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const MyCardsScreen(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Create Card'));
    await tester.pumpAndSettle();

    // Verify 48 hours and 7 days options are completely removed
    await tester.ensureVisible(find.text('24 hours (Default)'));
    await tester.tap(find.text('24 hours (Default)'));
    await tester.pumpAndSettle();

    expect(find.text('12 hours'), findsOneWidget);
    expect(find.text('48 hours'), findsNothing);
    expect(find.text('7 days'), findsNothing);
  });

  testWidgets('CardDetailScreen blocks inquiries and hides bookmark on expired card', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 915));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final expiredModel = LiveWorkCardModel(
      id: 2,
      title: 'Overdue Past Timestamp Card',
      status: 1,
      expiresAt: DateTime.now().subtract(const Duration(hours: 1)).toIso8601String(),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: CardDetailScreen(card: expiredModel),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Chat Now'), findsNothing);
    expect(find.text('Expired'), findsWidgets);
  });
}
