import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:quickmate/chat_detail_screen.dart';
import 'package:quickmate/chat_list_screen.dart';
import 'package:quickmate/core/app_theme.dart';
import 'package:quickmate/core/storage_service.dart';
import 'package:quickmate/screens/blocked_users_screen.dart';
import 'package:quickmate/screens/privacy_settings_screen.dart';
import 'package:quickmate/services/chat_notification_service.dart';
import 'package:quickmate/services/chat_service.dart';
import 'package:quickmate/services/presence_service.dart';

class _ChatModerationMockHttpOverrides extends HttpOverrides {
  bool isBlocked = false;
  bool blockedByMe = false;
  int? blockedById;
  bool isDeletedForMe = false;

  final List<String> requestLog = [];

  final List<Map<String, dynamic>> messages = [
    {
      'id': 1,
      'conversation_id': 10,
      'sender_id': 2,
      'is_from_me': false,
      'body': 'Hi there',
      'type': 'text',
      'created_at': '2026-11-29T10:00:00.000000Z',
    },
  ];

  @override
  HttpClient createHttpClient(SecurityContext? context) =>
      _MockClient(this);
}

class _MockClient implements HttpClient {
  final _ChatModerationMockHttpOverrides config;

  _MockClient(this.config);

  @override
  bool autoUncompress = true;

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async {
    config.requestLog.add('$method ${url.path}');
    return _MockRequest(method, url, config);
  }

  @override
  Future<HttpClientRequest> getUrl(Uri url) => openUrl('GET', url);

  @override
  Future<HttpClientRequest> postUrl(Uri url) => openUrl('POST', url);

  @override
  Future<HttpClientRequest> deleteUrl(Uri url) => openUrl('DELETE', url);

  @override
  void close({bool force = false}) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _MockRequest implements HttpClientRequest {
  @override
  final String method;
  final Uri url;
  final _ChatModerationMockHttpOverrides config;
  final Completer<HttpClientResponse> _doneCompleter =
      Completer<HttpClientResponse>();

  _MockRequest(this.method, this.url, this.config);

  @override
  final HttpHeaders headers = _MockHeaders();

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
    int statusCode = 200;
    late String body;

    if (path.endsWith('/chat/conversations/10/block') && method == 'POST') {
      config.isBlocked = true;
      config.blockedByMe = true;
      config.blockedById = 1;
      body = jsonEncode({
        'success': true,
        'message': 'User blocked.',
        'data': {
          'is_blocked': true,
          'blocked_by_id': 1,
          'blocked_by_me': true,
        },
      });
    } else if (path.endsWith('/chat/conversations/10/unblock') && method == 'POST') {
      if (config.isBlocked && !config.blockedByMe) {
        statusCode = 403;
        body = jsonEncode({
          'success': false,
          'message': 'Only the user who blocked this chat can unblock it.',
        });
      } else {
        config.isBlocked = false;
        config.blockedByMe = false;
        config.blockedById = null;
        body = jsonEncode({
          'success': true,
          'message': 'User unblocked.',
          'data': {
            'is_blocked': false,
            'blocked_by_id': null,
            'blocked_by_me': false,
          },
        });
      }
    } else if (path.endsWith('/chat/conversations/10') && method == 'DELETE') {
      config.isDeletedForMe = true;
      body = jsonEncode({
        'success': true,
        'message': 'Chat deleted.',
        'data': {
          'deleted': true,
          'is_blocked': config.isBlocked,
          'blocked_by_id': config.blockedById,
          'blocked_by_me': config.blockedByMe,
        },
      });
    } else if (path.endsWith('/chat/blocked-users')) {
      final list = (config.isBlocked && config.blockedByMe)
          ? [
              {
                'conversation_id': 10,
                'user': {
                  'id': 2,
                  'name': 'MUSICAFE',
                  'headline': 'Web Developer',
                },
                'blocked_at': '2026-11-29T10:15:00Z',
              },
            ]
          : <Map<String, dynamic>>[];
      body = jsonEncode({
        'success': true,
        'data': list,
      });
    } else if (path.endsWith('/chat/conversations/10/messages')) {
      body = jsonEncode({
        'success': true,
        'data': config.isDeletedForMe ? <Map<String, dynamic>>[] : config.messages,
        'meta': {
          'current_page': 1,
          'last_page': 1,
          'per_page': 30,
          'total': config.isDeletedForMe ? 0 : config.messages.length,
          'has_more': false,
          'is_blocked': config.isBlocked,
          'blocked_by_id': config.blockedById,
          'blocked_by_me': config.blockedByMe,
        },
      });
    } else if (path.endsWith('/chat/conversations') && method == 'POST') {
      body = jsonEncode({
        'success': true,
        'data': {
          'conversation_id': 10,
          'is_blocked': config.isBlocked,
          'blocked_by_id': config.blockedById,
          'blocked_by_me': config.blockedByMe,
        },
      });
    } else if (path.endsWith('/chat/conversations')) {
      final list = config.isDeletedForMe
          ? <Map<String, dynamic>>[]
          : [
              {
                'id': 10,
                'unread_count': 0,
                'is_blocked': config.isBlocked,
                'blocked_by_id': config.blockedById,
                'blocked_by_me': config.blockedByMe,
                'other_user': {
                  'id': 2,
                  'name': 'MUSICAFE',
                  'is_online': true,
                },
                'last_message': {
                  'id': 1,
                  'body': 'Hi there',
                  'is_from_me': false,
                  'created_at': '1m ago',
                },
              },
            ];
      body = jsonEncode({
        'success': true,
        'data': list,
      });
    } else if (path.endsWith('/chat/unread-count')) {
      body = jsonEncode({
        'success': true,
        'data': {'unread_count': 0},
      });
    } else if (path.endsWith('/user/profile')) {
      body = jsonEncode({
        'success': true,
        'data': {
          'id': 1,
          'name': 'Test User',
          'email': 'test@example.com',
          'show_location': true,
        },
      });
    } else if (path.contains('/users/') && path.endsWith('/profile')) {
      body = jsonEncode({
        'success': true,
        'data': {
          'id': 2,
          'name': 'MUSICAFE',
          'is_online': true,
        },
      });
    } else {
      body = jsonEncode({
        'success': true,
        'data': <String, dynamic>{},
      });
    }

    final response = _MockResponse(statusCode, body);
    if (!_doneCompleter.isCompleted) {
      _doneCompleter.complete(response);
    }
    return response;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _MockHeaders implements HttpHeaders {
  @override
  void add(String name, Object value, {bool preserveHeaderCase = false}) {}

  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {}

  @override
  void forEach(void Function(String name, List<String> values) action) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _MockResponse extends Stream<List<int>> implements HttpClientResponse {
  @override
  final int statusCode;
  final List<int> _bytes;

  _MockResponse(this.statusCode, String body) : _bytes = utf8.encode(body);

  @override
  int get contentLength => _bytes.length;

  @override
  HttpClientResponseCompressionState get compressionState =>
      HttpClientResponseCompressionState.notCompressed;

  @override
  final HttpHeaders headers = _MockHeaders();

  @override
  bool get isRedirect => false;

  @override
  bool get persistentConnection => false;

  @override
  String get reasonPhrase => statusCode == 200 ? 'OK' : 'Error';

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

  late _ChatModerationMockHttpOverrides mockHttp;

  setUp(() async {
    ChatService.resetUnreadCount();
    ChatNotificationService.stopListening();
    PresenceService.stopPeriodicPing();

    mockHttp = _ChatModerationMockHttpOverrides();
    HttpOverrides.global = mockHttp;

    SharedPreferences.setMockInitialValues({});
    await StorageService.reloadForTest();
    await StorageService.saveToken('mock-token');
  });

  tearDown(() {
    HttpOverrides.global = null;
    ChatService.resetUnreadCount();
    ChatNotificationService.stopListening();
    PresenceService.stopPeriodicPing();
  });

  test('ChatService supports block, unblock, delete, and blocked users list', () async {
    final blockRes = await ChatService.blockConversation(10);
    expect(blockRes.success, isTrue);
    expect(blockRes.blockStatus?.isBlocked, isTrue);
    expect(blockRes.blockStatus?.blockedByMe, isTrue);

    expect(await ChatService.deleteConversation(10), isTrue);
    expect(mockHttp.isDeletedForMe, isTrue);

    // Blocked user still appears in blocked users list even after chat delete
    final blockedList = await ChatService.fetchBlockedUsers();
    expect(blockedList, hasLength(1));
    expect(blockedList.first.name, equals('MUSICAFE'));
    expect(blockedList.first.conversationId, equals(10));

    final unblockRes = await ChatService.unblockConversation(10);
    expect(unblockRes.success, isTrue);
    expect(unblockRes.blockStatus?.isBlocked, isFalse);

    final afterUnblock = await ChatService.fetchBlockedUsers();
    expect(afterUnblock, isEmpty);
  });

  testWidgets('ChatDetailScreen replaces refresh with 3-dot menu and supports Block and Unblock',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const ChatDetailScreen(
          conversationId: 10,
          targetUserId: 2,
          chatData: {'id': '2', 'name': 'MUSICAFE', 'isOnline': true},
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    // Refresh button removed; 3-dot menu shown
    expect(find.byIcon(Icons.refresh_rounded), findsNothing);
    expect(find.byIcon(Icons.more_vert_rounded), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);

    // Open 3-dot menu: Block User & Delete Chat visible, no Refresh item
    await tester.tap(find.byIcon(Icons.more_vert_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Block User'), findsOneWidget);
    expect(find.text('Delete Chat'), findsOneWidget);
    expect(find.text('Refresh'), findsNothing);

    // Block user and confirm dialog
    await tester.tap(find.text('Block User'));
    await tester.pumpAndSettle();
    expect(find.text('Block MUSICAFE?'), findsOneWidget);
    await tester.tap(find.widgetWithText(ElevatedButton, 'Block User'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    await tester.pump();

    // Blocked state hides text input and offers Unblock option
    expect(find.byType(TextField), findsNothing);
    expect(find.text('Blocked'), findsAtLeastNWidgets(1));
    expect(find.text('You blocked MUSICAFE.'), findsOneWidget);
    expect(find.widgetWithText(ElevatedButton, 'Unblock'), findsOneWidget);

    // 3-dot menu now offers Unblock User instead of Block User
    await tester.tap(find.byIcon(Icons.more_vert_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Unblock User'), findsOneWidget);
    expect(find.text('Block User'), findsNothing);

    // Unblock via menu item
    await tester.tap(find.text('Unblock User'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ElevatedButton, 'Unblock User'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    await tester.pump();

    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('You blocked MUSICAFE.'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('Blocked recipient sees blocked banner without unblock option or text input',
      (WidgetTester tester) async {
    mockHttp.isBlocked = true;
    mockHttp.blockedByMe = false;
    mockHttp.blockedById = 2;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const ChatDetailScreen(
          conversationId: 10,
          targetUserId: 2,
          chatData: {'id': '2', 'name': 'MUSICAFE', 'isOnline': true},
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('Blocked'), findsAtLeastNWidgets(1));
    expect(find.byType(TextField), findsNothing);
    expect(find.text('Chat blocked. You cannot send messages to this user.'), findsOneWidget);
    expect(find.widgetWithText(ElevatedButton, 'Unblock'), findsNothing);

    await tester.tap(find.byIcon(Icons.more_vert_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Delete Chat'), findsOneWidget);
    expect(find.text('Block User'), findsNothing);
    expect(find.text('Unblock User'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('Delete Chat removes conversation from current user chat list only',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const ChatListScreen(),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('MUSICAFE'), findsOneWidget);

    await tester.tap(find.text('MUSICAFE'));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.more_vert_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete Chat'));
    await tester.pumpAndSettle();
    expect(find.text('Delete Chat?'), findsOneWidget);

    await tester.tap(find.widgetWithText(ElevatedButton, 'Delete Chat'));
    await tester.pumpAndSettle();

    expect(mockHttp.requestLog.contains('DELETE /api/v1/chat/conversations/10'), isTrue);
    expect(find.text('No conversations yet.'), findsOneWidget);
    expect(find.text('MUSICAFE'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('PrivacySettingsScreen opens Blocked Users and allows unblocking even after chat delete',
      (WidgetTester tester) async {
    mockHttp.isBlocked = true;
    mockHttp.blockedByMe = true;
    mockHttp.blockedById = 1;
    mockHttp.isDeletedForMe = true;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const PrivacySettingsScreen(),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    final blockedTile = find.text('Blocked Users');
    await tester.ensureVisible(blockedTile);
    await tester.tap(blockedTile);
    await tester.pumpAndSettle();

    expect(find.byType(BlockedUsersScreen), findsOneWidget);
    expect(find.text('MUSICAFE'), findsOneWidget);
    expect(find.text('Web Developer'), findsOneWidget);

    await tester.tap(find.widgetWithText(OutlinedButton, 'Unblock'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ElevatedButton, 'Unblock'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    await tester.pump();

    expect(mockHttp.isBlocked, isFalse);
    expect(find.text('No blocked users'), findsOneWidget);
    expect(find.text('MUSICAFE'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
