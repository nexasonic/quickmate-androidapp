import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:quickmate/core/api_config.dart';
import 'package:quickmate/core/storage_service.dart';
import 'package:quickmate/models/user_model.dart';
import 'package:quickmate/screens/settings_screen.dart';
import 'package:quickmate/services/profile_service.dart';
import 'package:quickmate/widgets/user_avatar.dart';

class _AvatarMockHttpOverrides extends HttpOverrides {
  final List<String> requests = [];

  @override
  HttpClient createHttpClient(SecurityContext? context) => _MockHttpClient(this);
}

class _MockHttpClient implements HttpClient {
  final _AvatarMockHttpOverrides config;

  _MockHttpClient(this.config);

  @override
  bool autoUncompress = true;

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async {
    config.requests.add('$method ${url.path}');
    return _MockHttpClientRequest(method, url);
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
    Map<String, dynamic> body = {'success': true, 'data': {}};
    int statusCode = 200;

    if (url.path.endsWith('/user/avatar/google') && method == 'POST') {
      body = {
        'success': true,
        'message': 'Google profile photo imported successfully.',
        'data': {
          'avatar_url': 'https://quickmate.nexasonic.com/storage/media/aa/bb/google.webp',
          'is_google_user': true,
          'can_import_google_photo': false,
        },
      };
    } else if (url.path.endsWith('/user/avatar') && method == 'DELETE') {
      body = {
        'success': true,
        'message': 'Profile photo removed.',
        'data': {
          'avatar_url': null,
          'is_google_user': true,
          'can_import_google_photo': true,
        },
      };
    } else if (url.path.endsWith('/user/profile') && method == 'GET') {
      body = {
        'success': true,
        'data': {
          'id': 42,
          'name': 'Alex',
          'email': 'alex@gmail.com',
          'is_google_user': false,
          'can_import_google_photo': false,
          'profile': {'show_location': true},
        },
      };
    } else if (url.path.contains('missing-avatar')) {
      statusCode = 404;
      body = {'error': 'Not found'};
    }

    final bytes = utf8.encode(jsonEncode(body));
    final resp = _MockHttpClientResponse(statusCode, bytes);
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

  setUp(() {
    HttpOverrides.global = _AvatarMockHttpOverrides();
  });

  tearDown(() {
    HttpOverrides.global = null;
  });

  test('ApiConfig.withCacheBuster preserves existing query params', () {
    expect(
      ApiConfig.withCacheBuster('https://quickmate.nexasonic.com/storage/media/a.webp', 123),
      'https://quickmate.nexasonic.com/storage/media/a.webp?t=123',
    );
    expect(
      ApiConfig.withCacheBuster('https://www.gravatar.com/avatar/abc?s=400', 456),
      'https://www.gravatar.com/avatar/abc?s=400&t=456',
    );
    expect(ApiConfig.withCacheBuster('', 123), '');
  });

  test('UserModel parses roleSelected, isGoogleUser, and canImportGooglePhoto', () {
    final model = UserModel.fromJson({
      'id': 11,
      'name': 'Sam',
      'email': 'sam@gmail.com',
      'role_selected': false,
      'is_google_user': true,
      'can_import_google_photo': true,
      'avatar_url': 'https://quickmate.nexasonic.com/storage/media/11.webp',
    });

    expect(model.roleSelected, false);
    expect(model.isGoogleUser, true);
    expect(model.canImportGooglePhoto, true);
    expect(model.avatarUrl, 'https://quickmate.nexasonic.com/storage/media/11.webp');

    final defaultModel = UserModel.fromJson({'id': 12, 'name': 'Guest'});
    expect(defaultModel.roleSelected, true);
    expect(defaultModel.isGoogleUser, false);
    expect(defaultModel.canImportGooglePhoto, false);
  });

  testWidgets('UserAvatar renders fallback on empty URL and failed network image', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              UserAvatar(
                imageUrl: null,
                fallback: Text('AB'),
              ),
              UserAvatar(
                imageUrl: 'https://quickmate.nexasonic.com/storage/missing-avatar.webp',
                fallback: Text('ERR'),
              ),
            ],
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('AB'), findsOneWidget);
    expect(find.text('ERR'), findsOneWidget);
  });

  test('ProfileService removeAvatarPhoto and importGoogleAvatar merge cached user fields', () async {
    SharedPreferences.setMockInitialValues({
      'auth_token': 'test-token',
      'user_profile': jsonEncode({
        'id': 42,
        'name': 'Alex',
        'email': 'alex@gmail.com',
        'account_type': 'freelancer',
        'is_google_user': true,
        'avatar_url': 'https://quickmate.nexasonic.com/storage/media/old.webp',
      }),
    });
    await StorageService.reloadForTest();

    final removeRes = await ProfileService.removeAvatarPhoto();
    expect(removeRes.success, true);

    var cached = StorageService.getUser()!;
    expect(cached['avatar_url'], null);
    expect(cached['account_type'], 'freelancer');
    expect(cached['can_import_google_photo'], true);

    final importRes = await ProfileService.importGoogleAvatar();
    expect(importRes.success, true);

    cached = StorageService.getUser()!;
    expect(cached['avatar_url'], 'https://quickmate.nexasonic.com/storage/media/aa/bb/google.webp');
    expect(cached['account_type'], 'freelancer');
    expect(cached['can_import_google_photo'], false);
  });

  testWidgets('SettingsScreen displays Connected Accounts section for logged-in user', (tester) async {
    SharedPreferences.setMockInitialValues({
      'auth_token': 'test-token',
      'user_profile': jsonEncode({
        'id': 42,
        'name': 'Alex',
        'email': 'alex@gmail.com',
        'is_google_user': false,
      }),
    });
    await StorageService.reloadForTest();

    await tester.pumpWidget(
      const MaterialApp(
        home: SettingsScreen(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Connected Accounts'), findsOneWidget);
    expect(find.text('Google'), findsOneWidget);
    expect(find.text('Connect'), findsOneWidget);
  });
}
