import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:quickmate/core/app_language.dart';
import 'package:quickmate/core/app_theme.dart';
import 'package:quickmate/core/storage_service.dart';
import 'package:quickmate/home_screen.dart';
import 'package:quickmate/models/announcement_model.dart';
import 'package:quickmate/services/chat_notification_service.dart';
import 'package:quickmate/services/chat_service.dart';
import 'package:quickmate/services/presence_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _AnnouncementMockHttpOverrides extends HttpOverrides {
  final List<String> requestLog = [];
  bool acknowledged = false;
  Map<String, dynamic>? pendingAnnouncement = {
    'id': 42,
    'title': 'Important Safety Update',
    'message': 'Please keep your profile details updated before posting new cards.',
    'type': 'warning',
    'type_label': 'Warning',
    'badge_label': 'Warning Notice',
    'ok_button_text': 'OK',
    'is_dismissible': false,
    'priority': 10,
    'version': 1,
  };

  @override
  HttpClient createHttpClient(SecurityContext? context) =>
      _AnnouncementMockHttpClient(this);
}

class _AnnouncementMockHttpClient implements HttpClient {
  final _AnnouncementMockHttpOverrides config;

  _AnnouncementMockHttpClient(this.config);

  @override
  bool autoUncompress = true;

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async {
    config.requestLog.add('$method ${url.path}');
    return _AnnouncementMockHttpRequest(method, url, config);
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

class _AnnouncementMockHttpRequest implements HttpClientRequest {
  @override
  final String method;
  final Uri url;
  final _AnnouncementMockHttpOverrides config;
  final Completer<HttpClientResponse> _doneCompleter =
      Completer<HttpClientResponse>();

  _AnnouncementMockHttpRequest(this.method, this.url, this.config);

  @override
  final HttpHeaders headers = _AnnouncementMockHttpHeaders();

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
  void write(Object? object) {}

  @override
  Future<HttpClientResponse> close() async {
    final path = url.path;
    Map<String, dynamic> body = {'success': true, 'data': {}};

    if (path.endsWith('/api/v1/home')) {
      body = {
        'success': true,
        'data': {
          'categories': [],
          'live_works': [],
          'services': [],
          'transports': [],
          'jobs': [],
          'freelancers': [],
          'businesses': [],
        },
      };
    } else if (path.endsWith('/api/v1/user/profile')) {
      body = {
        'success': true,
        'data': {
          'id': 7,
          'name': 'Test Member',
          'email': 'member@example.com',
          'account_type': 'normal',
          'role_selected': true,
          'user': {
            'id': 7,
            'name': 'Test Member',
            'email': 'member@example.com',
            'account_type': 'normal',
            'role_selected': true,
          },
        },
      };
    } else if (path.endsWith('/api/v1/chat/unread-count')) {
      body = {
        'success': true,
        'data': {'unread_users_count': 0},
      };
    } else if (path.endsWith('/api/v1/announcements/pending')) {
      body = {
        'success': true,
        'data': {
          'announcement': config.acknowledged ? null : config.pendingAnnouncement,
        },
      };
    } else if (path.endsWith('/api/v1/announcements/42/acknowledge') &&
        method == 'POST') {
      config.acknowledged = true;
      body = {
        'success': true,
        'data': {'acknowledged': true, 'announcement_id': 42},
      };
    }

    final response = _AnnouncementMockHttpResponse(jsonEncode(body));
    if (!_doneCompleter.isCompleted) {
      _doneCompleter.complete(response);
    }
    return response;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _AnnouncementMockHttpHeaders implements HttpHeaders {
  @override
  void add(String name, Object value, {bool preserveHeaderCase = false}) {}

  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {}

  @override
  void forEach(void Function(String name, List<String> values) action) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _AnnouncementMockHttpResponse extends Stream<List<int>>
    implements HttpClientResponse {
  final List<int> _bytes;

  _AnnouncementMockHttpResponse(String body) : _bytes = utf8.encode(body);

  @override
  int get statusCode => 200;

  @override
  int get contentLength => _bytes.length;

  @override
  HttpClientResponseCompressionState get compressionState =>
      HttpClientResponseCompressionState.notCompressed;

  @override
  final HttpHeaders headers = _AnnouncementMockHttpHeaders();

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

  late _AnnouncementMockHttpOverrides mockHttp;

  setUp(() async {
    PresenceService.resetTestState();
    ChatNotificationService.resetState(clearTestOverride: true);
    ChatService.resetUnreadCount();

    mockHttp = _AnnouncementMockHttpOverrides();
    HttpOverrides.global = mockHttp;

    SharedPreferences.setMockInitialValues({});
    await StorageService.init();
    await StorageService.clearSession();
    AppLanguage.currentLanguageCode = 'en';
    appLocaleNotifier.value = const Locale('en');

    PresenceService.targetPlatformOverride = TargetPlatform.android;
    PresenceService.checkPermissionOverride = () async => LocationPermission.always;
    PresenceService.isLocationServiceEnabledOverride = () async => true;
    PresenceService.getCurrentPositionOverride = (_) async => Position(
          longitude: 76.2673,
          latitude: 9.9312,
          timestamp: DateTime.now(),
          accuracy: 5.0,
          altitude: 0.0,
          altitudeAccuracy: 0.0,
          heading: 0.0,
          headingAccuracy: 0.0,
          speed: 0.0,
          speedAccuracy: 0.0,
        );
  });

  tearDown(() {
    PresenceService.stopPeriodicPing();
    PresenceService.resetTestState();
    ChatNotificationService.resetState(clearTestOverride: true);
    HttpOverrides.global = null;
  });

  test('AnnouncementModel parses all categories cleanly', () {
    final model = AnnouncementModel.fromJson({
      'id': 11,
      'title': 'System Maintenance',
      'message': 'App will restart at midnight.',
      'type': 'maintenance',
      'type_label': 'Maintenance',
      'badge_label': 'Downtime',
      'ok_button_text': 'Understood',
      'action_label': 'View Details',
      'action_url': '/subscriptions',
      'is_dismissible': false,
      'priority': 3,
      'version': 2,
    });

    expect(model.id, 11);
    expect(model.type, 'maintenance');
    expect(model.displayBadge, 'Downtime');
    expect(model.okButtonText, 'Understood');
    expect(model.isDismissible, isFalse);
    expect(model.version, 2);
  });

  testWidgets(
      'HomeScreen shows admin announcement for logged-in user and persists OK dismissal',
      (tester) async {
    await StorageService.saveToken('mock-token-123');
    await StorageService.saveUser({
      'id': 7,
      'name': 'Test Member',
      'email': 'member@example.com',
      'account_type': 'normal',
      'role_selected': true,
    });
    await StorageService.saveBackgroundLocationDisclosureShown(true);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const HomeScreen(),
      ),
    );

    await tester.pump();
    await tester.pumpAndSettle();

    expect(find.text('Important Safety Update'), findsOneWidget);
    expect(find.text('WARNING NOTICE'), findsOneWidget);
    expect(
      find.text('Please keep your profile details updated before posting new cards.'),
      findsOneWidget,
    );
    expect(find.widgetWithText(ElevatedButton, 'OK'), findsOneWidget);

    await tester.tap(find.widgetWithText(ElevatedButton, 'OK'));
    await tester.pumpAndSettle();

    expect(find.text('Important Safety Update'), findsNothing);
    expect(mockHttp.acknowledged, isTrue);
    expect(
      mockHttp.requestLog.contains('POST /api/v1/announcements/42/acknowledge'),
      isTrue,
    );

    // Mount HomeScreen again for same user -> server returns null -> modal stays hidden
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const HomeScreen(),
      ),
    );
    await tester.pump();
    await tester.pumpAndSettle();

    expect(find.text('Important Safety Update'), findsNothing);
    PresenceService.stopPeriodicPing();
  });
}
