import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:quickmate/core/api_config.dart';
import 'package:quickmate/core/app_theme.dart';
import 'package:quickmate/core/storage_service.dart';
import 'package:quickmate/home_screen.dart';
import 'package:quickmate/services/chat_notification_service.dart';
import 'package:quickmate/services/chat_service.dart';
import 'package:quickmate/services/presence_service.dart';

class _GpsMockHttpOverrides extends HttpOverrides {
  final List<String> paths = [];

  @override
  HttpClient createHttpClient(SecurityContext? context) => _GpsMockHttpClient(this);
}

class _GpsMockHttpClient implements HttpClient {
  final _GpsMockHttpOverrides config;

  _GpsMockHttpClient(this.config);

  @override
  bool autoUncompress = true;

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async {
    config.paths.add('$method ${url.path}');
    return _GpsMockHttpRequest(url);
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

class _GpsMockHttpRequest implements HttpClientRequest {
  final Uri url;
  final Completer<HttpClientResponse> _doneCompleter = Completer<HttpClientResponse>();

  _GpsMockHttpRequest(this.url);

  @override
  final HttpHeaders headers = _GpsMockHttpHeaders();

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
    late final String body;
    if (url.host.contains('nominatim')) {
      body = jsonEncode({
        'address': {'city': 'Kochi'},
      });
    } else if (url.path.endsWith('/home')) {
      body = jsonEncode({
        'success': true,
        'data': {
          'categories': [],
          'latest_live_works': [],
          'live_works': [],
        },
      });
    } else if (url.path.endsWith('/chat/unread-count')) {
      body = jsonEncode({
        'success': true,
        'data': {'unread_count': 0},
      });
    } else {
      body = jsonEncode({'success': true, 'data': <String, dynamic>{}});
    }

    final response = _GpsMockHttpResponse(200, body);
    if (!_doneCompleter.isCompleted) {
      _doneCompleter.complete(response);
    }
    return response;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _GpsMockHttpHeaders implements HttpHeaders {
  @override
  void add(String name, Object value, {bool preserveHeaderCase = false}) {}

  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {}

  @override
  void forEach(void Function(String name, List<String> values) action) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _GpsMockHttpResponse extends Stream<List<int>> implements HttpClientResponse {
  @override
  final int statusCode;
  final List<int> _bytes;

  _GpsMockHttpResponse(this.statusCode, String body) : _bytes = utf8.encode(body);

  @override
  int get contentLength => _bytes.length;

  @override
  HttpClientResponseCompressionState get compressionState =>
      HttpClientResponseCompressionState.notCompressed;

  @override
  final HttpHeaders headers = _GpsMockHttpHeaders();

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

Position _fakePosition(double lat, double lng) {
  return Position(
    longitude: lng,
    latitude: lat,
    timestamp: DateTime.now(),
    accuracy: 5.0,
    altitude: 0.0,
    altitudeAccuracy: 0.0,
    heading: 0.0,
    headingAccuracy: 0.0,
    speed: 0.0,
    speedAccuracy: 0.0,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _GpsMockHttpOverrides mockHttp;

  setUp(() async {
    PresenceService.resetTestState();
    ChatNotificationService.resetState(clearTestOverride: true);
    ChatService.resetUnreadCount();

    mockHttp = _GpsMockHttpOverrides();
    HttpOverrides.global = mockHttp;

    SharedPreferences.setMockInitialValues({'auth_token': 'mock-token'});
    await StorageService.init();
    await StorageService.clearSession();
    await StorageService.saveToken('mock-token');
  });

  tearDown(() {
    PresenceService.resetTestState();
    ChatNotificationService.resetState(clearTestOverride: true);
    HttpOverrides.global = null;
  });

  test('GPS off on Android invokes Play Services resolution (getCurrentPosition) and updates live location when accepted',
      () async {
    PresenceService.targetPlatformOverride = TargetPlatform.android;
    PresenceService.checkPermissionOverride = () async => LocationPermission.denied;
    bool requestedPermission = false;
    PresenceService.requestPermissionOverride = () async {
      requestedPermission = true;
      return LocationPermission.whileInUse;
    };
    PresenceService.isLocationServiceEnabledOverride = () async => false;

    bool invokedAndroidResolution = false;
    PresenceService.getCurrentPositionOverride = (settings) async {
      invokedAndroidResolution = true;
      expect(settings, isA<AndroidSettings>());
      return _fakePosition(9.9312328, 76.2673041);
    };

    final enabled = await PresenceService.ensureDeviceGpsEnabled();

    expect(requestedPermission, isTrue);
    expect(invokedAndroidResolution, isTrue);
    expect(enabled, isTrue);
    expect(PresenceService.currentLatitude, closeTo(9.9312328, 0.0001));
    expect(PresenceService.currentLongitude, closeTo(76.2673041, 0.0001));
    expect(PresenceService.currentPlaceName, 'Kochi');
    expect(mockHttp.paths.any((p) => p.endsWith('/presence/ping')), isTrue);
  });

  testWidgets('When GPS remains off on app open, HomeScreen shows Turn On GPS prompt and opens Location Settings',
      (tester) async {
    PresenceService.targetPlatformOverride = TargetPlatform.android;
    PresenceService.checkPermissionOverride = () async => LocationPermission.whileInUse;
    PresenceService.isLocationServiceEnabledOverride = () async => false;
    PresenceService.getCurrentPositionOverride = (_) async {
      throw const LocationServiceDisabledException();
    };
    bool openedLocationSettings = false;
    PresenceService.openLocationSettingsOverride = () async {
      openedLocationSettings = true;
      return true;
    };

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const HomeScreen(),
      ),
    );
    await tester.pump();
    await tester.pumpAndSettle();

    expect(find.text('Turn On Mobile GPS'), findsOneWidget);
    expect(find.text('Turn On GPS'), findsOneWidget);

    await tester.tap(find.text('Turn On GPS'));
    await tester.pumpAndSettle();

    expect(openedLocationSettings, isTrue);

    PresenceService.stopPeriodicPing();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('When location permission is deniedForever, prompt offers Open Settings', (tester) async {
    PresenceService.targetPlatformOverride = TargetPlatform.android;
    PresenceService.checkPermissionOverride = () async => LocationPermission.deniedForever;
    bool openedAppSettings = false;
    PresenceService.openAppSettingsOverride = () async {
      openedAppSettings = true;
      return true;
    };

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const HomeScreen(),
      ),
    );
    await tester.pump();
    await tester.pumpAndSettle();

    expect(find.text('Location Permission Required'), findsOneWidget);
    expect(find.text('Open Settings'), findsOneWidget);

    await tester.tap(find.text('Open Settings'));
    await tester.pumpAndSettle();

    expect(openedAppSettings, isTrue);

    PresenceService.stopPeriodicPing();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets(
      'When whileInUse GPS is active on Android, HomeScreen shows Background Location Disclosure once and opens App Settings on Continue',
      (tester) async {
    PresenceService.targetPlatformOverride = TargetPlatform.android;
    PresenceService.checkPermissionOverride = () async => LocationPermission.whileInUse;
    PresenceService.isLocationServiceEnabledOverride = () async => true;
    PresenceService.getCurrentPositionOverride = (_) async => _fakePosition(9.9312328, 76.2673041);
    bool openedAppSettings = false;
    PresenceService.openAppSettingsOverride = () async {
      openedAppSettings = true;
      return true;
    };

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const HomeScreen(),
      ),
    );
    await tester.pump();
    await tester.pumpAndSettle();

    expect(find.text('Background Location Disclosure'), findsOneWidget);
    expect(find.textContaining('even when the app is closed or not in use'), findsOneWidget);
    expect(find.text('Continue'), findsOneWidget);
    expect(find.text('Not now'), findsOneWidget);

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(openedAppSettings, isTrue);
    expect(StorageService.hasShownBackgroundLocationDisclosure(), isTrue);

    PresenceService.stopPeriodicPing();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  test('ApiConfig targets live production server endpoints without local IP', () {
    expect(ApiConfig.baseUrl, 'https://quickmate.nexasonic.com/api/v1');
    expect(ApiConfig.storageUrl, 'https://quickmate.nexasonic.com/storage/');
    expect(ApiConfig.baseUrl.contains('10.0.2.2'), isFalse);
    expect(ApiConfig.fixImageUrl('/storage/cards/a.png'), 'https://quickmate.nexasonic.com/storage/cards/a.png');
    expect(ApiConfig.fixImageUrl('cards/a.png'), 'https://quickmate.nexasonic.com/storage/cards/a.png');
    expect(
      ApiConfig.fixImageUrl('https://quickmate.nexasonic.com/storage/cards/a.png'),
      'https://quickmate.nexasonic.com/storage/cards/a.png',
    );
  });
}
