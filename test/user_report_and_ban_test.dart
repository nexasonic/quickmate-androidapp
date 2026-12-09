import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:quickmate/core/api_config.dart';
import 'package:quickmate/core/api_service.dart';
import 'package:quickmate/core/storage_service.dart';
import 'package:quickmate/models/user_model.dart';
import 'package:quickmate/user_public_profile_screen.dart';

class _ReportMockHttpOverrides extends HttpOverrides {
  bool returnProfile404 = false;
  bool returnBanned403 = false;
  final List<Map<String, dynamic>> submittedReports = [];

  @override
  HttpClient createHttpClient(SecurityContext? context) => _MockClient(this);
}

class _MockClient implements HttpClient {
  final _ReportMockHttpOverrides config;

  _MockClient(this.config);

  @override
  bool autoUncompress = true;

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async {
    return _MockRequest(method, url, config);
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

class _MockRequest implements HttpClientRequest {
  @override
  final String method;
  final Uri url;
  final _ReportMockHttpOverrides config;
  final List<int> _bodyBytes = [];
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
    int statusCode = 200;
    late String body;

    if (config.returnBanned403) {
      statusCode = 403;
      body = jsonEncode({
        'success': false,
        'banned': true,
        'message': 'Your account has been banned: Policy violation.',
      });
    } else if (path.endsWith('/profile') && method == 'GET') {
      if (config.returnProfile404) {
        statusCode = 404;
        body = jsonEncode({
          'success': false,
          'message': 'User profile not found.',
        });
      } else {
        body = jsonEncode({
          'success': true,
          'data': {
            'id': 2,
            'name': 'Alex Plumber',
            'email': 'alex@example.com',
            'account_type': 'freelancer',
            'is_verified': true,
            'show_location': true,
            'show_phone': false,
            'show_whatsapp': false,
            'show_social_links': true,
            'allow_messages': true,
            'rating': 4.8,
            'reviews_count': 2,
            'reviews': [],
            'profile': {
              'bio': 'Experienced technician',
              'tagline': 'Fast fixes',
              'headline': 'Senior Plumber',
              'location': 'Kochi',
              'availability_status': 'Available for Work',
              'working_hours': '9 AM - 6 PM',
              'last_seen_human': 'Online',
              'is_online': true,
            },
            'user_media': [],
            'media': [],
            'skills': [],
            'experiences': [],
            'educations': [],
          },
        });
      }
    } else if (path.endsWith('/users/2/report') && method == 'POST') {
      final decoded = jsonDecode(utf8.decode(_bodyBytes)) as Map<String, dynamic>;
      config.submittedReports.add(decoded);
      statusCode = 201;
      body = jsonEncode({
        'success': true,
        'message': 'Thank you. Your report has been submitted for review.',
        'data': {
          'id': 99,
          'reported_user_id': 2,
          'reporter_id': 1,
          'reason': decoded['reason'],
          'description': decoded['description'],
          'status': 'pending',
        },
      });
    } else {
      statusCode = 404;
      body = jsonEncode({'success': false, 'message': 'Not found'});
    }

    final response = _MockHttpResponse(statusCode, utf8.encode(body));
    _doneCompleter.complete(response);
    return response;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _MockHeaders implements HttpHeaders {
  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {}

  @override
  void add(String name, Object value, {bool preserveHeaderCase = false}) {}

  @override
  void removeAll(String name) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _MockHttpResponse extends Stream<List<int>> implements HttpClientResponse {
  @override
  final int statusCode;
  final List<int> bytes;

  _MockHttpResponse(this.statusCode, this.bytes);

  @override
  int get contentLength => bytes.length;

  @override
  HttpClientResponseCompressionState get compressionState =>
      HttpClientResponseCompressionState.notCompressed;

  @override
  HttpHeaders get headers => _MockHeaders();

  @override
  bool get isRedirect => false;

  @override
  bool get persistentConnection => false;

  @override
  String get reasonPhrase => '';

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
  late _ReportMockHttpOverrides mockHttp;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await StorageService.reloadForTest();
    mockHttp = _ReportMockHttpOverrides();
    HttpOverrides.global = mockHttp;
  });

  tearDown(() {
    HttpOverrides.global = null;
  });

  testWidgets('Top 3-dot menu reports another user via modal popup', (tester) async {
    await StorageService.saveToken('valid-token');
    await StorageService.saveUser({
      'id': 1,
      'name': 'Reporter User',
      'email': 'reporter@example.com',
    });

    final targetUser = UserModel(
      id: 2,
      name: 'Alex Plumber',
      email: 'alex@example.com',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: UserPublicProfileScreen(user: targetUser),
      ),
    );
    await tester.pumpAndSettle();

    // 3-dot menu button is visible at the top AppBar
    final moreMenu = find.byIcon(Icons.more_vert_rounded);
    expect(moreMenu, findsOneWidget);

    await tester.tap(moreMenu);
    await tester.pumpAndSettle();

    // Report this user option appears
    expect(find.text('Report this user'), findsOneWidget);
    await tester.tap(find.text('Report this user'));
    await tester.pumpAndSettle();

    // Modal opens
    expect(find.text('Report Alex Plumber'), findsOneWidget);

    // Submitting short description shows validation error
    await tester.enterText(find.byType(TextField), 'short');
    await tester.tap(find.text('Submit Report'));
    await tester.pumpAndSettle();
    expect(find.text('Please write at least 10 characters explaining the issue.'), findsOneWidget);
    expect(mockHttp.submittedReports, isEmpty);

    // Submitting valid description submits POST report
    await tester.enterText(
      find.byType(TextField),
      'Asked for money upfront and stopped replying.',
    );
    await tester.tap(find.text('Submit Report'));
    await tester.pumpAndSettle();

    expect(mockHttp.submittedReports.length, 1);
    expect(mockHttp.submittedReports.first['reason'], 'spam');
    expect(
      mockHttp.submittedReports.first['description'],
      'Asked for money upfront and stopped replying.',
    );
    expect(find.text('Report Submitted'), findsOneWidget);
  });

  testWidgets('3-dot menu prompts login for guest and hides on own profile', (tester) async {
    final targetUser = UserModel(
      id: 2,
      name: 'Alex Plumber',
      email: 'alex@example.com',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: UserPublicProfileScreen(user: targetUser),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.more_vert_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Report this user'));
    await tester.pumpAndSettle();

    expect(find.text('Sign In Required'), findsOneWidget);

    // Own profile hides 3-dot report menu
    await StorageService.saveToken('valid-token');
    await StorageService.saveUser({
      'id': 2,
      'name': 'Alex Plumber',
      'email': 'alex@example.com',
    });

    await tester.pumpWidget(
      MaterialApp(
        home: UserPublicProfileScreen(user: targetUser),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.more_vert_rounded), findsNothing);
  });

  testWidgets('Banned user 403 clears session and 404 profile shows unavailable state', (tester) async {
    await StorageService.saveToken('banned-token');
    await StorageService.saveUser({
      'id': 1,
      'name': 'Banned User',
      'email': 'banned@example.com',
    });

    mockHttp.returnBanned403 = true;
    final res = await ApiService.get(ApiConfig.profile);
    expect(res.statusCode, 403);
    expect(StorageService.hasToken(), isFalse);

    mockHttp.returnBanned403 = false;
    mockHttp.returnProfile404 = true;
    await tester.pumpWidget(
      MaterialApp(
        home: UserPublicProfileScreen(
          user: UserModel(id: 2, name: 'Banned Target'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Profile Unavailable'), findsOneWidget);
  });
}
