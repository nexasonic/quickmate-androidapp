import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:quickmate/chat_detail_screen.dart';
import 'package:quickmate/core/app_theme.dart';
import 'package:quickmate/core/storage_service.dart';
import 'package:quickmate/models/chat_model.dart';

class _MockChatHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) => _MockChatHttpClient();
}

class _MockChatHttpClient implements HttpClient {
  @override
  bool autoUncompress = true;

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async {
    return _MockChatHttpRequest(method, url);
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

class _MockChatHttpRequest implements HttpClientRequest {
  @override
  final String method;
  final Uri url;
  final List<int> _bodyBytes = [];
  final Completer<HttpClientResponse> _doneCompleter = Completer<HttpClientResponse>();

  _MockChatHttpRequest(this.method, this.url);

  @override
  final HttpHeaders headers = _MockChatHttpHeaders();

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
  void add(List<int> data) => _bodyBytes.addAll(data);

  @override
  Future<void> addStream(Stream<List<int>> stream) async {
    await for (final chunk in stream) {
      _bodyBytes.addAll(chunk);
    }
  }

  @override
  Future<HttpClientResponse> close() async {
    late final HttpClientResponse response;
    if (method == 'POST' && url.path.endsWith('/messages')) {
      final decoded = jsonDecode(utf8.decode(_bodyBytes)) as Map<String, dynamic>;
      final nowIso = DateTime.now().toUtc().toIso8601String();
      response = _MockChatHttpResponse(
        201,
        jsonEncode({
          'success': true,
          'data': {
            'id': 202,
            'conversation_id': 1,
            'sender_id': 1,
            'is_from_me': true,
            'body': decoded['body'],
            // Simulate backend POST response omitting created_at_human and sending ISO UTC with 000000Z
            'created_at': '${nowIso.split('.').first}.000000Z',
          },
        }),
      );
    } else if (url.path.endsWith('/messages')) {
      response = _MockChatHttpResponse(
        200,
        jsonEncode({
          'success': true,
          'data': [
            {
              'id': 201,
              'conversation_id': 1,
              'sender_id': 1,
              'is_from_me': true,
              'body': 'hi',
              'created_at': '2026-11-27 14:34:43',
              'created_at_human': '11 seconds ago',
            },
            {
              'id': 200,
              'conversation_id': 1,
              'sender_id': 2,
              'is_from_me': false,
              'body': 'Referenced Live Work: Web Developer',
              'type': 'work_card',
              'meta': {
                'title': 'Web Developer',
                'subtitle': 'IT & Software',
                'badge': 'Live Work',
                'budget': 'Negotiable',
              },
              'created_at': '2026-11-27 04:05:00',
              'created_at_human': '3 minutes ago',
            },
          ],
        }),
      );
    } else {
      response = _MockChatHttpResponse(200, jsonEncode({'success': true, 'data': {}}));
    }

    if (!_doneCompleter.isCompleted) {
      _doneCompleter.complete(response);
    }
    return response;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _MockChatHttpHeaders implements HttpHeaders {
  @override
  void add(String name, Object value, {bool preserveHeaderCase = false}) {}

  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {}

  @override
  void forEach(void Function(String name, List<String> values) action) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _MockChatHttpResponse extends Stream<List<int>> implements HttpClientResponse {
  @override
  final int statusCode;
  final List<int> _bytes;

  _MockChatHttpResponse(this.statusCode, String body) : _bytes = utf8.encode(body);

  @override
  int get contentLength => _bytes.length;

  @override
  HttpClientResponseCompressionState get compressionState =>
      HttpClientResponseCompressionState.notCompressed;

  @override
  final HttpHeaders headers = _MockChatHttpHeaders();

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

String _expectedAmPm(DateTime dt) {
  final local = dt.toLocal();
  final period = local.hour >= 12 ? 'PM' : 'AM';
  final hour12 = local.hour % 12 == 0 ? 12 : local.hour % 12;
  final minute = local.minute.toString().padLeft(2, '0');
  return '$hour12:$minute $period';
}

void main() {
  test('ChatMessageModel formats timestamps as local AM/PM time only', () {
    const utcIso = '2026-11-27T12:34:43.000000Z';
    final expectedUtcLocal = _expectedAmPm(DateTime.parse(utcIso));

    final msgMissingHuman = ChatMessageModel.fromJson({
      'id': 1,
      'conversation_id': 10,
      'sender_id': 2,
      'is_from_me': true,
      'body': 'Hi',
      'created_at': utcIso,
    });
    expect(msgMissingHuman.formattedTime, equals(expectedUtcLocal));
    expect(msgMissingHuman.createdAtHuman, equals(expectedUtcLocal));
    expect(msgMissingHuman.formattedTime, isNot(contains('000000Z')));

    final msgIsoInHuman = ChatMessageModel.fromJson({
      'id': 2,
      'conversation_id': 10,
      'sender_id': 2,
      'is_from_me': true,
      'body': 'Hi',
      'created_at_human': utcIso,
    });
    expect(msgIsoInHuman.formattedTime, equals(expectedUtcLocal));

    final msgWithServerRelativeHuman = ChatMessageModel.fromJson({
      'id': 3,
      'conversation_id': 10,
      'sender_id': 2,
      'is_from_me': true,
      'body': 'hi',
      'created_at': utcIso,
      'created_at_human': '11 seconds ago',
    });
    expect(msgWithServerRelativeHuman.formattedTime, equals(expectedUtcLocal));
    expect(msgWithServerRelativeHuman.formattedTime, isNot(contains('ago')));

    // 12-hour boundary checks on local timestamps (time-only, no date)
    expect(ChatMessageModel.formatCreatedAtHuman('3 minutes ago', '2026-01-15 00:05:00'), equals('12:05 AM'));
    expect(ChatMessageModel.formatCreatedAtHuman('2 days ago', '2026-01-15 09:07:00'), equals('9:07 AM'));
    expect(ChatMessageModel.formatCreatedAtHuman('1 month ago', '2026-01-15 12:00:00'), equals('12:00 PM'));
    expect(ChatMessageModel.formatCreatedAtHuman(null, '2026-01-15 13:09:00'), equals('1:09 PM'));
    expect(ChatMessageModel.formatCreatedAtHuman(null, '2026-01-15 23:59:00'), equals('11:59 PM'));

    // Pre-formatted AM/PM fallback when created_at is absent, while rejecting relative strings
    expect(ChatMessageModel.formatCreatedAtHuman('8:30pm', null), equals('8:30 PM'));
    expect(ChatMessageModel.formatCreatedAtHuman('3 minutes ago', null), isNull);
  });

  testWidgets('ChatDetailScreen displays AM/PM time only on each message instead of relative ago text', (tester) async {
    HttpOverrides.global = _MockChatHttpOverrides();
    addTearDown(() => HttpOverrides.global = null);

    SharedPreferences.setMockInitialValues({'auth_token': 'mock-token'});
    await StorageService.init();

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const ChatDetailScreen(
          conversationId: 1,
          chatData: {'id': '2', 'name': 'MUSICAFE'},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('4:05 AM'), findsOneWidget);
    expect(find.text('2:34 PM'), findsOneWidget);
    expect(find.textContaining('ago'), findsNothing);
    expect(find.textContaining('2026'), findsNothing);

    await tester.enterText(find.byType(TextField), 'Hello there');
    await tester.tap(find.byIcon(Icons.send_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Hello there'), findsOneWidget);
    expect(find.text('Just now'), findsNothing);
    expect(find.textContaining('ago'), findsNothing);
    expect(find.textContaining('000000Z'), findsNothing);
    expect(find.textContaining('T12:'), findsNothing);

    final amPmWidgets = find.byWidgetPredicate(
      (widget) => widget is Text && RegExp(r'^\d{1,2}:\d{2} (AM|PM)$').hasMatch(widget.data ?? ''),
    );
    expect(amPmWidgets, findsNWidgets(3));
  });
}
