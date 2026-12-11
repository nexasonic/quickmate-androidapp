import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:quickmate/core/api_service.dart';
import 'package:quickmate/core/app_language.dart';
import 'package:quickmate/core/app_theme.dart';
import 'package:quickmate/core/storage_service.dart';
import 'package:quickmate/my_cards_screen.dart';
import 'package:quickmate/services/live_work_service.dart';

class _SanitizerMockHttpOverrides extends HttpOverrides {
  final List<Map<String, dynamic>> postedCards = [];
  bool failNextPostWithSqlLeak = false;

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    return _SanitizerMockHttpClient(this);
  }
}

class _SanitizerMockHttpClient implements HttpClient {
  final _SanitizerMockHttpOverrides config;
  _SanitizerMockHttpClient(this.config);

  @override
  bool autoUncompress = true;

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async {
    return _SanitizerMockHttpRequest(method, url, config);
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

class _SanitizerMockHttpRequest implements HttpClientRequest {
  @override
  final String method;
  final Uri url;
  final _SanitizerMockHttpOverrides config;
  final List<int> _bodyBytes = [];
  final Completer<HttpClientResponse> _done = Completer<HttpClientResponse>();

  _SanitizerMockHttpRequest(this.method, this.url, this.config);

  @override
  final HttpHeaders headers = _SanitizerMockHeaders();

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

    if (method == 'POST' && url.path.endsWith('/my-cards/live-work')) {
      final decoded = jsonDecode(utf8.decode(_bodyBytes)) as Map<String, dynamic>;
      config.postedCards.add(decoded);
      if (config.failNextPostWithSqlLeak) {
        response = _SanitizerMockResponse(
          500,
          jsonEncode({
            'success': false,
            'message': "SQLSTATE[01000]: Warning: 1265 Data truncated for column 'price_type'",
          }),
        );
      } else {
        response = _SanitizerMockResponse(
          201,
          jsonEncode({'success': true, 'message': 'Card created successfully.', 'data': {'id': 12}}),
        );
      }
    } else if (url.path.endsWith('/categories')) {
      response = _SanitizerMockResponse(
        200,
        jsonEncode({
          'success': true,
          'data': [
            {'id': 2, 'name': 'Plumbing', 'type': 1},
          ],
        }),
      );
    } else if (url.path.endsWith('/my-cards')) {
      response = _SanitizerMockResponse(200, jsonEncode({'success': true, 'data': []}));
    } else if (url.path.endsWith('/subscriptions/overview')) {
      response = _SanitizerMockResponse(
        200,
        jsonEncode({'success': true, 'data': null}),
      );
    } else {
      response = _SanitizerMockResponse(200, jsonEncode({'success': true, 'data': <String, dynamic>{}}));
    }

    if (!_done.isCompleted) {
      _done.complete(response);
    }
    return response;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _SanitizerMockHeaders implements HttpHeaders {
  @override
  void add(String name, Object value, {bool preserveHeaderCase = false}) {}

  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {}

  @override
  void forEach(void Function(String name, List<String> values) action) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _SanitizerMockResponse extends Stream<List<int>> implements HttpClientResponse {
  @override
  final int statusCode;
  final List<int> _bytes;

  _SanitizerMockResponse(this.statusCode, String body) : _bytes = utf8.encode(body);

  @override
  int get contentLength => _bytes.length;

  @override
  HttpClientResponseCompressionState get compressionState => HttpClientResponseCompressionState.notCompressed;

  @override
  final HttpHeaders headers = _SanitizerMockHeaders();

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
  test('ApiResponse scrubs raw SQL, HTML, and PHP trace errors and maps error codes cleanly', () async {
    SharedPreferences.setMockInitialValues({'app_language_code': 'en'});
    await StorageService.reloadForTest();
    AppLanguage.initLanguage();

    final sqlResp = ApiResponse.fromJson({
      'success': false,
      'message': "SQLSTATE[23000]: Integrity constraint violation: 1048 Column 'category_id' cannot be null (SQL: insert into live_work_cards ...)",
    }, 500);
    expect(sqlResp.message.contains('SQLSTATE'), isFalse);
    expect(sqlResp.message.contains('live_work_cards'), isFalse);
    expect(sqlResp.message, equals(AppLanguage.trCode('server_error_code', params: {'code': '500'})));

    final htmlResp = ApiResponse.fromJson({
      'success': false,
      'message': '<!DOCTYPE html><html>Ignition Trace C:\\mine\\quickmate\\vendor\\laravel\\file.php on line 10</html>',
    }, 500);
    expect(htmlResp.message.contains('<html'), isFalse);
    expect(htmlResp.message.contains('vendor'), isFalse);

    final codedResp = ApiResponse.fromJson({
      'success': false,
      'error_code': 'DATABASE_ERROR',
      'message': 'raw text should be ignored',
    }, 500);
    expect(codedResp.message, equals(AppLanguage.trCode('database_busy_error')));

    // Localized check (Malayalam)
    await AppLanguage.setLanguage('ml');
    final dupMl = ApiResponse.fromJson({
      'success': false,
      'error_code': 'DUPLICATE_ENTRY',
      'message': 'Duplicate entry raw',
    }, 422);
    expect(dupMl.message, equals(AppLanguage.trCode('duplicate_record_error')));
    await AppLanguage.setLanguage('en');
  });

  testWidgets('MyCardsScreen sends valid hourly+price_unit for Per Hour and keeps modal open on error without leaking SQL', (tester) async {
    await AppLanguage.setLanguage('en');
    LiveWorkService.clearCategoryCache();
    final mockHttp = _SanitizerMockHttpOverrides()..failNextPostWithSqlLeak = true;
    HttpOverrides.global = mockHttp;
    addTearDown(() => HttpOverrides.global = null);

    SharedPreferences.setMockInitialValues({
      'auth_token': 'mock-token',
      'app_language_code': 'en',
      'user_profile': jsonEncode({'id': 1, 'name': 'Test User', 'email': 'test@example.com'}),
    });
    await StorageService.reloadForTest();
    await AppLanguage.setLanguage('en');

    await tester.binding.setSurfaceSize(const Size(412, 915));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(MaterialApp(theme: AppTheme.lightTheme, home: const MyCardsScreen()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Create Card'));
    await tester.pumpAndSettle();

    await tester.enterText(find.widgetWithText(TextField, 'Enter your task title'), 'Hourly Electrician');
    await tester.tap(find.text('Choose one').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Plumbing'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.textContaining('BUDGET TYPE', findRichText: true));
    await tester.tap(find.byType(DropdownButtonFormField<String>).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Per Hour').last);
    await tester.pumpAndSettle();

    await tester.enterText(find.widgetWithText(TextField, 'e.g. 500'), '400');
    await tester.pump();

    await tester.ensureVisible(find.text('Publish Card'));
    await tester.tap(find.text('Publish Card'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    // Must send enum-compatible 'hourly' + price_unit='per hour'
    expect(mockHttp.postedCards, hasLength(1));
    expect(mockHttp.postedCards.first['price_type'], equals('hourly'));
    expect(mockHttp.postedCards.first['price_unit'], equals('per hour'));

    // Raw SQL error must never be shown; modal stays open so form values are preserved
    expect(find.textContaining('SQLSTATE'), findsNothing);
    expect(find.text('Create Live Work Card'), findsOneWidget);

    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
  });
}
