import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:quickmate/core/app_theme.dart';
import 'package:quickmate/core/storage_service.dart';
import 'package:quickmate/profile_screen.dart';
import 'package:quickmate/screens/privacy_settings_screen.dart';
import 'package:quickmate/screens/settings_screen.dart';

class _PrivacyMenuMockHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) => _MockHttpClient();
}

class _MockHttpClient implements HttpClient {
  @override
  bool autoUncompress = true;

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async {
    return _MockHttpClientRequest(method, url);
  }

  @override
  Future<HttpClientRequest> getUrl(Uri url) => openUrl('GET', url);

  @override
  void close({bool force = false}) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _MockHttpClientRequest implements HttpClientRequest {
  @override
  final String method;
  final Uri url;
  final Completer<HttpClientResponse> _done = Completer<HttpClientResponse>();
  final _MockHttpHeaders _headers = _MockHttpHeaders();

  _MockHttpClientRequest(this.method, this.url);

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
  void add(List<int> data) {}

  @override
  Future<void> addStream(Stream<List<int>> stream) async {
    await stream.drain<void>();
  }

  @override
  void write(Object? object) {}

  @override
  Future<HttpClientResponse> close() {
    final bytes = utf8.encode(jsonEncode({
      'success': true,
      'data': {
        'id': 42,
        'name': 'Alex',
        'email': 'alex@gmail.com',
        'profile': {'show_location': true},
      },
    }));
    final resp = _MockHttpClientResponse(200, bytes);
    _done.complete(resp);
    return Future.value(resp);
  }

  @override
  Future<HttpClientResponse> get done => _done.future;

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _MockHttpHeaders implements HttpHeaders {
  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {}

  @override
  void add(String name, Object value, {bool preserveHeaderCase = false}) {}

  @override
  void forEach(void Function(String name, List<String> values) action) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _MockHttpClientResponse extends Stream<List<int>> implements HttpClientResponse {
  @override
  final int statusCode;
  final List<int> bytes;

  _MockHttpClientResponse(this.statusCode, this.bytes);

  @override
  int get contentLength => bytes.length;

  @override
  HttpClientResponseCompressionState get compressionState =>
      HttpClientResponseCompressionState.notCompressed;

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
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    return Stream<List<int>>.fromIterable([bytes]).listen(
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
    HttpOverrides.global = _PrivacyMenuMockHttpOverrides();
    SharedPreferences.setMockInitialValues({
      'auth_token': 'test-token',
      'user_profile': jsonEncode({
        'id': 42,
        'name': 'Alex',
        'email': 'alex@gmail.com',
      }),
    });
    await StorageService.reloadForTest();
  });

  tearDown(() {
    HttpOverrides.global = null;
  });

  testWidgets('SettingsScreen does not display Privacy & Location menu', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const SettingsScreen(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Privacy & Location'), findsNothing);
    expect(
      find.text('Phone, WhatsApp, social links, location, and messaging controls'),
      findsNothing,
    );
  });

  testWidgets('ProfileScreen displays Privacy & Location under Settings and above Help & Support', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const ProfileScreen(),
      ),
    );
    await tester.pumpAndSettle();

    final settingsFinder = find.text('Settings');
    final privacyFinder = find.text('Privacy & Location');
    final helpFinder = find.text('Help & Support');

    expect(settingsFinder, findsOneWidget);
    expect(privacyFinder, findsOneWidget);
    expect(helpFinder, findsOneWidget);
    expect(
      find.text('Phone, WhatsApp, social links, location, and messaging controls'),
      findsOneWidget,
    );

    final settingsY = tester.getTopLeft(settingsFinder).dy;
    final privacyY = tester.getTopLeft(privacyFinder).dy;
    final helpY = tester.getTopLeft(helpFinder).dy;

    expect(privacyY, greaterThan(settingsY));
    expect(privacyY, lessThan(helpY));

    await tester.ensureVisible(privacyFinder);
    await tester.tap(privacyFinder);
    await tester.pumpAndSettle();

    expect(find.byType(PrivacySettingsScreen), findsOneWidget);
  });
}
