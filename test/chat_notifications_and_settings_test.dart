import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:quickmate/chat_detail_screen.dart';
import 'package:quickmate/core/app_theme.dart';
import 'package:quickmate/core/storage_service.dart';
import 'package:quickmate/models/chat_model.dart';
import 'package:quickmate/screens/settings_screen.dart';
import 'package:quickmate/services/chat_notification_service.dart';
import 'package:quickmate/services/profile_service.dart';

class _MockNotifHttpOverrides extends HttpOverrides {
  List<Map<String, dynamic>> conversations = [];
  List<Map<String, dynamic>> messages = [];
  Map<String, dynamic> profilePayload = {
    'id': 1,
    'name': 'Person B',
    'email': 'personb@example.com',
    'profile': {
      'notif_job_alerts': true,
      'notif_messages': true,
      'notif_promotions': false,
      'show_location': true,
    },
  };
  final List<Map<String, dynamic>> profilePutBodies = [];

  @override
  HttpClient createHttpClient(SecurityContext? context) => _MockNotifHttpClient(this);
}

class _MockNotifHttpClient implements HttpClient {
  final _MockNotifHttpOverrides config;

  _MockNotifHttpClient(this.config);

  @override
  bool autoUncompress = true;

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async {
    return _MockNotifHttpRequest(method, url, config);
  }

  @override
  Future<HttpClientRequest> getUrl(Uri url) => openUrl('GET', url);

  @override
  Future<HttpClientRequest> postUrl(Uri url) => openUrl('POST', url);

  @override
  Future<HttpClientRequest> putUrl(Uri url) => openUrl('PUT', url);

  @override
  void close({bool force = false}) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _MockNotifHttpRequest implements HttpClientRequest {
  @override
  final String method;
  final Uri url;
  final _MockNotifHttpOverrides config;
  final List<int> _bodyBytes = [];
  final Completer<HttpClientResponse> _doneCompleter = Completer<HttpClientResponse>();

  _MockNotifHttpRequest(this.method, this.url, this.config);

  @override
  final HttpHeaders headers = _MockNotifHttpHeaders();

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
  void add(List<int> data) {
    _bodyBytes.addAll(data);
  }

  @override
  Future<void> addStream(Stream<List<int>> stream) async {
    await for (final chunk in stream) {
      _bodyBytes.addAll(chunk);
    }
  }

  @override
  Future<HttpClientResponse> close() async {
    final path = url.path;
    late final HttpClientResponse response;

    if (path.endsWith('/chat/conversations') && method == 'GET') {
      response = _MockNotifHttpResponse(
        200,
        jsonEncode({'success': true, 'data': config.conversations}),
      );
    } else if (RegExp(r'/chat/conversations/\d+/messages$').hasMatch(path) && method == 'GET') {
      response = _MockNotifHttpResponse(
        200,
        jsonEncode({
          'success': true,
          'data': config.messages,
          'meta': {'is_blocked': false, 'blocked_by_me': false},
        }),
      );
    } else if (path.endsWith('/user/profile') && method == 'GET') {
      response = _MockNotifHttpResponse(
        200,
        jsonEncode({'success': true, 'data': config.profilePayload}),
      );
    } else if (path.endsWith('/user/profile') && method == 'PUT') {
      final raw = utf8.decode(_bodyBytes);
      if (raw.isNotEmpty) {
        final parsed = jsonDecode(raw);
        if (parsed is Map<String, dynamic>) {
          config.profilePutBodies.add(parsed);
        }
      }
      response = _MockNotifHttpResponse(
        200,
        jsonEncode({'success': true, 'data': config.profilePayload}),
      );
    } else {
      response = _MockNotifHttpResponse(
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

class _MockNotifHttpHeaders implements HttpHeaders {
  @override
  void add(String name, Object value, {bool preserveHeaderCase = false}) {}

  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {}

  @override
  void forEach(void Function(String name, List<String> values) action) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _MockNotifHttpResponse extends Stream<List<int>> implements HttpClientResponse {
  @override
  final int statusCode;
  final List<int> _bytes;

  _MockNotifHttpResponse(this.statusCode, String body) : _bytes = utf8.encode(body);

  @override
  int get contentLength => _bytes.length;

  @override
  HttpClientResponseCompressionState get compressionState =>
      HttpClientResponseCompressionState.notCompressed;

  @override
  final HttpHeaders headers = _MockNotifHttpHeaders();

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

  late _MockNotifHttpOverrides mockHttp;

  setUp(() async {
    ChatNotificationService.resetState(clearTestOverride: true);
    mockHttp = _MockNotifHttpOverrides();
    HttpOverrides.global = mockHttp;

    SharedPreferences.setMockInitialValues({'auth_token': 'mock-token'});
    await StorageService.init();
    await StorageService.clearSession();
    await StorageService.saveToken('mock-token');
  });

  tearDown(() {
    ChatNotificationService.resetState(clearTestOverride: true);
    HttpOverrides.global = null;
  });

  test('Android/iOS notification details & channels reflect sound and vibration settings', () {
    final both = ChatNotificationService.buildNotificationDetails(
      soundEnabled: true,
      vibrateEnabled: true,
    );
    expect(both.android?.channelId, ChatNotificationService.channelSoundAndVibrate);
    expect(both.android?.playSound, isTrue);
    expect(both.android?.enableVibration, isTrue);
    expect(both.android?.vibrationPattern, isNotNull);
    expect(both.android?.silent, isFalse);
    expect(both.android?.importance, Importance.max);
    expect(both.iOS?.presentSound, isTrue);

    final soundOnly = ChatNotificationService.buildNotificationDetails(
      soundEnabled: true,
      vibrateEnabled: false,
    );
    expect(soundOnly.android?.channelId, ChatNotificationService.channelSoundOnly);
    expect(soundOnly.android?.playSound, isTrue);
    expect(soundOnly.android?.enableVibration, isFalse);
    expect(soundOnly.android?.vibrationPattern, isNull);
    expect(soundOnly.android?.silent, isFalse);
    expect(soundOnly.iOS?.presentSound, isTrue);

    final vibrateOnly = ChatNotificationService.buildNotificationDetails(
      soundEnabled: false,
      vibrateEnabled: true,
    );
    expect(vibrateOnly.android?.channelId, ChatNotificationService.channelVibrateOnly);
    expect(vibrateOnly.android?.playSound, isFalse);
    expect(vibrateOnly.android?.enableVibration, isTrue);
    expect(vibrateOnly.android?.vibrationPattern, isNotNull);
    expect(vibrateOnly.android?.silent, isFalse);
    expect(vibrateOnly.iOS?.presentSound, isFalse);

    final silent = ChatNotificationService.buildNotificationDetails(
      soundEnabled: false,
      vibrateEnabled: false,
    );
    expect(silent.android?.channelId, ChatNotificationService.channelSilent);
    expect(silent.android?.playSound, isFalse);
    expect(silent.android?.enableVibration, isFalse);
    expect(silent.android?.vibrationPattern, isNull);
    expect(silent.android?.silent, isTrue);
    expect(silent.iOS?.presentSound, isFalse);
  });

  test('checkForNewMessages triggers notifications with sound/vibrate flags and deduplicates properly', () async {
    final dispatched = <Map<String, dynamic>>[];
    ChatNotificationService.notificationDispatcherOverride = (
      convo, {
      required bool soundEnabled,
      required bool vibrateEnabled,
    }) async {
      dispatched.add({
        'convo_id': convo.id,
        'sender': convo.otherUserName,
        'body': convo.lastMessageBody,
        'sound': soundEnabled,
        'vibrate': vibrateEnabled,
      });
    };

    mockHttp.conversations = [
      {
        'id': 11,
        'unread_count': 1,
        'is_blocked': false,
        'other_user': {'id': 201, 'name': 'Person A', 'is_online': true},
        'last_message': {
          'id': 501,
          'body': 'Hello, are you available?',
          'is_from_me': false,
          'created_at': '2026-11-29T16:30:00Z',
        },
      },
    ];

    // 1. Default sound + vibrate ON
    await ChatNotificationService.checkForNewMessages();
    expect(dispatched.length, 1);
    expect(dispatched.last['sender'], 'Person A');
    expect(dispatched.last['body'], 'Hello, are you available?');
    expect(dispatched.last['sound'], isTrue);
    expect(dispatched.last['vibrate'], isTrue);

    // 2. Repeated poll of same message does NOT re-notify
    await ChatNotificationService.checkForNewMessages();
    expect(dispatched.length, 1);

    // 3. New message with same text (new id) DOES notify, respecting turned-off tone & vibrate
    await StorageService.saveNotifSound(false);
    await StorageService.saveNotifVibrate(false);
    mockHttp.conversations = [
      {
        'id': 11,
        'unread_count': 2,
        'is_blocked': false,
        'other_user': {'id': 201, 'name': 'Person A', 'is_online': true},
        'last_message': {
          'id': 502,
          'body': 'Hello, are you available?',
          'is_from_me': false,
          'created_at': '2026-11-29T16:31:00Z',
        },
      },
    ];

    await ChatNotificationService.checkForNewMessages();
    expect(dispatched.length, 2);
    expect(dispatched.last['sound'], isFalse);
    expect(dispatched.last['vibrate'], isFalse);

    // 4. Master chat notification toggle OFF suppresses notification
    await StorageService.saveNotifMessages(false);
    mockHttp.conversations = [
      {
        'id': 11,
        'unread_count': 3,
        'is_blocked': false,
        'other_user': {'id': 201, 'name': 'Person A', 'is_online': true},
        'last_message': {
          'id': 503,
          'body': 'Please reply',
          'is_from_me': false,
          'created_at': '2026-11-29T16:32:00Z',
        },
      },
    ];

    await ChatNotificationService.checkForNewMessages();
    expect(dispatched.length, 2);
  });

  testWidgets('Clicking notification opens ChatDetailScreen both from cold-start and active app', (tester) async {
    mockHttp.messages = [
      {
        'id': 900,
        'conversation_id': 25,
        'sender_id': 305,
        'is_from_me': false,
        'body': 'Hi Person B, need plumbing help!',
        'type': 'text',
        'created_at': '2026-11-29T16:35:00Z',
      },
    ];

    final convo = ConversationModel(
      id: 25,
      otherUserId: 305,
      otherUserName: 'Person A | Plumber',
      isOnline: true,
      lastMessageBody: 'Hi Person B, need plumbing help!',
      unreadCount: 1,
    );
    final payload = ChatNotificationService.encodePayload(convo);

    // Cold start: notification tap arrives before Home/navigation is ready
    ChatNotificationService.handleNotificationTap(payload);
    expect(ChatNotificationService.hasPendingNotification, isTrue);

    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: ChatNotificationService.navigatorKey,
        theme: AppTheme.lightTheme,
        home: const Scaffold(body: Center(child: Text('Home Placeholder'))),
      ),
    );

    // Once app navigation becomes ready, pending notification opens ChatDetailScreen
    ChatNotificationService.markAppNavigationReady();
    await tester.pumpAndSettle();

    expect(ChatNotificationService.hasPendingNotification, isFalse);
    expect(find.byType(ChatDetailScreen), findsOneWidget);
    expect(find.text('Person A | Plumber'), findsOneWidget);
    expect(find.text('Hi Person B, need plumbing help!'), findsOneWidget);

    // Tapping the same notification while already viewing this chat does not duplicate
    ChatNotificationService.handleNotificationTap(payload);
    await tester.pumpAndSettle();
    expect(find.byType(ChatDetailScreen), findsOneWidget);

    // Pop back to Home Placeholder
    ChatNotificationService.navigatorKey.currentState!.pop();
    await tester.pumpAndSettle();
    expect(find.text('Home Placeholder'), findsOneWidget);

    // Active/background tap for another person opens their ChatDetailScreen directly
    final otherPayload = ChatNotificationService.encodePayload(
      ConversationModel(
        id: 26,
        otherUserId: 306,
        otherUserName: 'Suresh Electrician',
        isOnline: false,
      ),
    );
    ChatNotificationService.handleNotificationTap(otherPayload);
    await tester.pumpAndSettle();

    expect(find.byType(ChatDetailScreen), findsOneWidget);
    expect(find.text('Suresh Electrician'), findsOneWidget);

    // Legacy pipe payload parsing also works
    final parsedLegacy = ChatNotificationService.parsePayload('44|88|Ramesh');
    expect(parsedLegacy?.conversationId, 44);
    expect(parsedLegacy?.otherUserId, 88);
    expect(parsedLegacy?.otherUserName, 'Ramesh');

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('Settings allows turning off Notification Tone and Vibration, persists across sync, and controls notifications',
      (tester) async {
    final dispatched = <Map<String, dynamic>>[];
    ChatNotificationService.notificationDispatcherOverride = (
      convo, {
      required bool soundEnabled,
      required bool vibrateEnabled,
    }) async {
      dispatched.add({'sound': soundEnabled, 'vibrate': vibrateEnabled});
    };

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const SettingsScreen(),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.byType(SettingsScreen), findsOneWidget);
    expect(find.text('Notification Tone'), findsOneWidget);
    expect(find.text('Vibration'), findsOneWidget);

    // Turn OFF Notification Tone
    final soundSwitch = find.widgetWithText(SwitchListTile, 'Notification Tone');
    await tester.ensureVisible(soundSwitch);
    expect(tester.widget<SwitchListTile>(soundSwitch).value, isTrue);
    await tester.tap(soundSwitch);
    await tester.pumpAndSettle();

    expect(tester.widget<SwitchListTile>(soundSwitch).value, isFalse);
    expect(StorageService.getNotifSound(), isFalse);
    expect(mockHttp.profilePutBodies.any((b) => b['notif_sound'] == false), isTrue);

    // Turn OFF Vibration
    final vibrateSwitch = find.widgetWithText(SwitchListTile, 'Vibration');
    await tester.ensureVisible(vibrateSwitch);
    expect(tester.widget<SwitchListTile>(vibrateSwitch).value, isTrue);
    await tester.tap(vibrateSwitch);
    await tester.pumpAndSettle();

    expect(tester.widget<SwitchListTile>(vibrateSwitch).value, isFalse);
    expect(StorageService.getNotifVibrate(), isFalse);
    expect(mockHttp.profilePutBodies.any((b) => b['notif_vibrate'] == false), isTrue);

    // Simulate server sync where backend doesn't return notif_sound/notif_vibrate
    await ProfileService.fetchUserProfile();
    expect(StorageService.getNotifSound(), isFalse);
    expect(StorageService.getNotifVibrate(), isFalse);

    // Incoming message now fires silently without sound or vibration
    mockHttp.conversations = [
      {
        'id': 99,
        'unread_count': 1,
        'is_blocked': false,
        'other_user': {'id': 401, 'name': 'Person A'},
        'last_message': {
          'id': 801,
          'body': 'Silent check',
          'is_from_me': false,
          'created_at': '2026-11-29T16:40:00Z',
        },
      },
    ];
    await ChatNotificationService.checkForNewMessages();
    expect(dispatched.length, 1);
    expect(dispatched.last['sound'], isFalse);
    expect(dispatched.last['vibrate'], isFalse);

    // Turn both back ON and confirm next incoming message uses sound & vibration
    await tester.ensureVisible(soundSwitch);
    await tester.tap(soundSwitch);
    await tester.pumpAndSettle();
    await tester.ensureVisible(vibrateSwitch);
    await tester.tap(vibrateSwitch);
    await tester.pumpAndSettle();
    expect(StorageService.getNotifSound(), isTrue);
    expect(StorageService.getNotifVibrate(), isTrue);

    mockHttp.conversations = [
      {
        'id': 99,
        'unread_count': 2,
        'is_blocked': false,
        'other_user': {'id': 401, 'name': 'Person A'},
        'last_message': {
          'id': 802,
          'body': 'Loud check',
          'is_from_me': false,
          'created_at': '2026-11-29T16:41:00Z',
        },
      },
    ];
    await ChatNotificationService.checkForNewMessages();
    expect(dispatched.length, 2);
    expect(dispatched.last['sound'], isTrue);
    expect(dispatched.last['vibrate'], isTrue);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
