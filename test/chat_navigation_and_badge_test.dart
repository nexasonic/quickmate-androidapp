import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:quickmate/chat_list_screen.dart';
import 'package:quickmate/core/app_theme.dart';
import 'package:quickmate/core/storage_service.dart';
import 'package:quickmate/home_screen.dart';
import 'package:quickmate/services/auth_service.dart';
import 'package:quickmate/services/chat_notification_service.dart';
import 'package:quickmate/services/chat_service.dart';
import 'package:quickmate/services/presence_service.dart';

class _MockBadgeHttpOverrides extends HttpOverrides {
  int unreadCount;
  bool return404ForUnreadCount = false;
  List<Map<String, dynamic>> conversations;

  _MockBadgeHttpOverrides({
    this.unreadCount = 0,
    List<Map<String, dynamic>>? conversations,
  }) : conversations = conversations ??
            [
              {
                'id': 1,
                'unread_count': unreadCount,
                'other_user': {
                  'id': 2,
                  'name': 'MUSICAFE',
                  'is_online': true,
                },
                'last_message': {
                  'body': "What's up",
                  'is_from_me': false,
                  'created_at': '2026-11-29T15:00:00.000000Z',
                },
              },
            ];

  @override
  HttpClient createHttpClient(SecurityContext? context) => _MockBadgeHttpClient(this);
}

class _MockBadgeHttpClient implements HttpClient {
  final _MockBadgeHttpOverrides config;

  _MockBadgeHttpClient(this.config);

  @override
  bool autoUncompress = true;

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async {
    return _MockBadgeHttpRequest(method, url, config);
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

class _MockBadgeHttpRequest implements HttpClientRequest {
  @override
  final String method;
  final Uri url;
  final _MockBadgeHttpOverrides config;
  final Completer<HttpClientResponse> _doneCompleter = Completer<HttpClientResponse>();

  _MockBadgeHttpRequest(this.method, this.url, this.config);

  @override
  final HttpHeaders headers = _MockBadgeHttpHeaders();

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
    late final HttpClientResponse response;
    final path = url.path;

    if (path.endsWith('/chat/unread-count')) {
      if (config.return404ForUnreadCount) {
        response = _MockBadgeHttpResponse(
          404,
          jsonEncode({'success': false, 'message': 'Not found'}),
        );
      } else {
        response = _MockBadgeHttpResponse(
          200,
          jsonEncode({
            'success': true,
            'data': {'unread_count': config.unreadCount},
          }),
        );
      }
    } else if (path.endsWith('/chat/conversations')) {
      response = _MockBadgeHttpResponse(
        200,
        jsonEncode({
          'success': true,
          'data': config.conversations,
        }),
      );
    } else {
      response = _MockBadgeHttpResponse(
        200,
        jsonEncode({'success': true, 'data': <String, dynamic>{}}),
      );
    }

    if (!_doneCompleter.isCompleted) {
      _doneCompleter.complete(response);
    }
    return response;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _MockBadgeHttpHeaders implements HttpHeaders {
  @override
  void add(String name, Object value, {bool preserveHeaderCase = false}) {}

  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {}

  @override
  void forEach(void Function(String name, List<String> values) action) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _MockBadgeHttpResponse extends Stream<List<int>> implements HttpClientResponse {
  @override
  final int statusCode;
  final List<int> _bytes;

  _MockBadgeHttpResponse(this.statusCode, String body) : _bytes = utf8.encode(body);

  @override
  int get contentLength => _bytes.length;

  @override
  HttpClientResponseCompressionState get compressionState =>
      HttpClientResponseCompressionState.notCompressed;

  @override
  final HttpHeaders headers = _MockBadgeHttpHeaders();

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

  tearDown(() {
    ChatService.resetUnreadCount();
    ChatNotificationService.stopListening();
    PresenceService.stopPeriodicPing();
  });

  test('ChatService updates unreadCountNotifier from unread-count, conversations, and logout', () async {
    final mockOverrides = _MockBadgeHttpOverrides(
      unreadCount: 4,
      conversations: [
        {
          'id': 1,
          'unread_count': 2,
          'other_user': {'id': 2, 'name': 'User A'},
        },
        {
          'id': 2,
          'unread_count': 3,
          'other_user': {'id': 3, 'name': 'User B'},
        },
      ],
    );
    HttpOverrides.global = mockOverrides;
    addTearDown(() => HttpOverrides.global = null);

    SharedPreferences.setMockInitialValues({});
    await StorageService.init();
    await StorageService.clearSession();

    // Guest user stays at 0
    expect(await ChatService.fetchUnreadCount(), equals(0));
    expect(ChatService.unreadCountNotifier.value, equals(0));

    // Logged-in user reads /chat/unread-count
    await StorageService.saveToken('mock-token');
    expect(await ChatService.fetchUnreadCount(), equals(4));
    expect(ChatService.unreadCountNotifier.value, equals(4));

    // 404 fallback computes sum from /chat/conversations
    mockOverrides.return404ForUnreadCount = true;
    expect(await ChatService.fetchUnreadCount(), equals(5));
    expect(ChatService.unreadCountNotifier.value, equals(5));

    // Logout resets unread count
    await AuthService.logout();
    expect(ChatService.unreadCountNotifier.value, equals(0));
  });

  testWidgets('ChatListScreen has a top back button that pops back to previous page', (tester) async {
    final mockOverrides = _MockBadgeHttpOverrides(unreadCount: 1);
    HttpOverrides.global = mockOverrides;
    addTearDown(() => HttpOverrides.global = null);

    SharedPreferences.setMockInitialValues({'auth_token': 'mock-token'});
    await StorageService.init();
    await StorageService.saveToken('mock-token');

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const ChatListScreen()),
                  );
                },
                child: const Text('Open Chat'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open Chat'));
    await tester.pumpAndSettle();

    expect(find.text('Chat'), findsOneWidget);
    expect(find.text('MUSICAFE'), findsOneWidget);
    expect(find.byIcon(Icons.arrow_back_rounded), findsOneWidget);

    await tester.tap(find.byIcon(Icons.arrow_back_rounded));
    await tester.pumpAndSettle();

    expect(find.text('Open Chat'), findsOneWidget);
  });

  testWidgets('HomeChatIconButton shows unread count badge, navigates to ChatListScreen, and refreshes on back', (tester) async {
    final mockOverrides = _MockBadgeHttpOverrides(unreadCount: 3);
    HttpOverrides.global = mockOverrides;
    addTearDown(() => HttpOverrides.global = null);

    SharedPreferences.setMockInitialValues({'auth_token': 'mock-token'});
    await StorageService.init();
    await StorageService.saveToken('mock-token');

    await ChatService.fetchUnreadCount();

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: HomeChatIconButton(
                iconColor: AppTheme.primary(context),
                onPressed: () async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const ChatListScreen()),
                  );
                  await ChatService.fetchUnreadCount();
                },
              ),
            ),
          ),
        ),
      ),
    );

    // Badge shows unread count 3
    expect(find.byIcon(Icons.chat_bubble_outline_rounded), findsOneWidget);
    expect(find.text('3'), findsOneWidget);

    // Verify 99+ formatting when unread count exceeds 99
    ChatService.unreadCountNotifier.value = 120;
    await tester.pump();
    expect(find.text('99+'), findsOneWidget);

    // Navigate to ChatListScreen, simulate messages read, and return via back button
    mockOverrides.unreadCount = 0;
    mockOverrides.conversations = [
      {
        'id': 1,
        'unread_count': 0,
        'other_user': {'id': 2, 'name': 'MUSICAFE', 'is_online': true},
        'last_message': {'body': "What's up", 'is_from_me': false},
      },
    ];

    await tester.tap(find.byIcon(Icons.chat_bubble_outline_rounded));
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.arrow_back_rounded), findsOneWidget);
    await tester.tap(find.byIcon(Icons.arrow_back_rounded));
    await tester.pumpAndSettle();

    expect(find.text('99+'), findsNothing);
    expect(find.text('3'), findsNothing);
    expect(find.text('0'), findsNothing);
  });
}
