import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:quickmate/card_detail_screen.dart';
import 'package:quickmate/core/api_config.dart';
import 'package:quickmate/core/app_theme.dart';
import 'package:quickmate/core/storage_service.dart';
import 'package:quickmate/map_view_screen.dart';
import 'package:quickmate/services/presence_service.dart';

class _MockMapAndDetailHttpOverrides extends HttpOverrides {
  final List<Uri> requestedUrls = [];
  final List<String?> authHeaders = [];

  @override
  HttpClient createHttpClient(SecurityContext? context) => _MockMapHttpClient(this);
}

class _MockMapHttpClient implements HttpClient {
  final _MockMapAndDetailHttpOverrides config;

  _MockMapHttpClient(this.config);

  @override
  bool autoUncompress = true;

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async {
    return _MockMapHttpRequest(method, url, config);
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

class _MockMapHttpRequest implements HttpClientRequest {
  @override
  final String method;
  final Uri url;
  final _MockMapAndDetailHttpOverrides config;
  final Completer<HttpClientResponse> _doneCompleter = Completer<HttpClientResponse>();

  _MockMapHttpRequest(this.method, this.url, this.config);

  @override
  final HttpHeaders headers = _MockMapHttpHeaders();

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
    config.requestedUrls.add(url);
    config.authHeaders.add((headers as _MockMapHttpHeaders).valuesMap['authorization']);

    late final HttpClientResponse response;
    final path = url.path;

    if (path.endsWith('/map/cards')) {
      response = _MockMapHttpResponse(
        200,
        jsonEncode({
          'success': true,
          'data': {
            'center': {'latitude': 9.8920, 'longitude': 76.7190},
            'pins': [
              {
                'pin_id': 'pin_1_abcd1234',
                'id': 11,
                'type': 'multi',
                'title': 'YOU',
                'circle_label': 'YOU',
                'is_current_user': true,
                'show_location': true,
                'is_live_location': true,
                'location': 'Thudanganaad',
                'latitude': 9.8920,
                'longitude': 76.7190,
                'distance_km': 0.0,
                'cards_count': 2,
                'price': null,
                'currency': 'INR',
                'thumbnail_url': null,
                'cards': [
                  {
                    'id': 11,
                    'type': 'live_work',
                    'type_label': 'Live Work',
                    'title': 'Driver',
                    'price': null,
                    'currency': 'INR',
                    'location': 'Thudanganaad',
                    'latitude': 9.8920,
                    'longitude': 76.7190,
                    'distance_km': 0.0,
                    'thumbnail_url': null,
                  },
                  {
                    'id': 12,
                    'type': 'live_work',
                    'type_label': 'Live Work',
                    'title': 'Web Developer',
                    'price': 500,
                    'currency': 'INR',
                    'location': 'Thudanganaad',
                    'latitude': 9.8920,
                    'longitude': 76.7190,
                    'distance_km': 0.0,
                    'thumbnail_url': null,
                  },
                ],
                'user': {
                  'id': 1,
                  'name': 'JAISON PETER',
                  'is_verified': true,
                  'avatar_url': null,
                  'show_location': true,
                },
              },
            ],
          },
        }),
      );
    } else if (path.endsWith('/cards/live-work/12')) {
      response = _MockMapHttpResponse(
        200,
        jsonEncode({
          'success': true,
          'data': {
            'id': 12,
            'card_type': 'live_work',
            'title': 'Web Developer',
            'description': 'Full-stack Flutter and Laravel work available immediately.',
            'price': 500,
            'price_type': 'fixed',
            'currency': 'INR',
            'location': 'Thudanganaad',
            'latitude': 9.8920,
            'longitude': 76.7190,
            'distance_km': 0.0,
            'status': 1,
            'rating': 4.8,
            'reviews_count': 2,
            'category': {'id': 13, 'name': 'Others'},
            'medias': <dynamic>[],
            'reviews': <dynamic>[],
            'user': {
              'id': 1,
              'name': 'JAISON PETER',
              'account_type': 'provider',
              'is_verified': true,
              'rating': 4.9,
              'reviews_count': 5,
              'show_location': true,
              'location': 'Thudanganaad',
              'is_online': true,
              'last_seen_human': 'Online',
            },
          },
        }),
      );
    } else {
      response = _MockMapHttpResponse(
        400,
        jsonEncode({'success': false, 'message': 'Invalid card type specified.'}),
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

class _MockMapHttpHeaders implements HttpHeaders {
  final Map<String, String> valuesMap = {};

  @override
  void add(String name, Object value, {bool preserveHeaderCase = false}) {
    valuesMap[name.toLowerCase()] = value.toString();
  }

  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {
    valuesMap[name.toLowerCase()] = value.toString();
  }

  @override
  void forEach(void Function(String name, List<String> values) action) {
    valuesMap.forEach((k, v) => action(k, [v]));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _MockMapHttpResponse extends Stream<List<int>> implements HttpClientResponse {
  @override
  final int statusCode;
  final List<int> _bytes;

  _MockMapHttpResponse(this.statusCode, String body) : _bytes = utf8.encode(body);

  @override
  int get contentLength => _bytes.length;

  @override
  HttpClientResponseCompressionState get compressionState =>
      HttpClientResponseCompressionState.notCompressed;

  @override
  final HttpHeaders headers = _MockMapHttpHeaders();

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
    PresenceService.stopPeriodicPing();
  });

  test('MapPinModel.parsePinsList expands multi-card pin entries and ApiConfig normalizes multi type', () {
    final pins = MapPinModel.parsePinsList([
      {
        'id': 11,
        'type': 'multi',
        'title': 'YOU',
        'is_current_user': true,
        'show_location': true,
        'latitude': 9.8920,
        'longitude': 76.7190,
        'thumbnail_url': 'https://example.com/car.jpg',
        'cards': [
          {
            'id': 11,
            'type': 'live_work',
            'title': 'Driver',
            'thumbnail_url': 'https://example.com/car.jpg',
          },
          {
            'id': 12,
            'type': 'live_work',
            'title': 'Web Developer',
            'price': 500,
            'thumbnail_url': null,
          },
        ],
        'user': {
          'id': 1,
          'name': 'JAISON PETER',
          'show_location': true,
        },
      },
    ]);

    expect(pins, hasLength(2));
    expect(pins[0].id, equals(11));
    expect(pins[0].title, equals('Driver'));
    expect(pins[0].type, equals('live_work'));
    expect(pins[0].thumbnailUrl, equals('https://example.com/car.jpg'));
    expect(pins[0].isCurrentUser, isTrue);

    expect(pins[1].id, equals(12));
    expect(pins[1].title, equals('Web Developer'));
    expect(pins[1].type, equals('live_work'));
    expect(pins[1].thumbnailUrl, isNull);
    expect(pins[1].userId, equals(1));

    expect(ApiConfig.cardDetail('multi', 12), endsWith('/cards/live-work/12'));
    expect(ApiConfig.cardDetail('live_work', 12), endsWith('/cards/live-work/12'));
  });

  testWidgets('MapViewScreen lists both cards under YOU circle and opens full CardDetailScreen with provider profile', (tester) async {
    final mockHttp = _MockMapAndDetailHttpOverrides();
    HttpOverrides.global = mockHttp;
    addTearDown(() => HttpOverrides.global = null);

    SharedPreferences.setMockInitialValues({'auth_token': 'mock-token'});
    await StorageService.init();
    await StorageService.saveToken('mock-token');
    await StorageService.saveUser({
      'id': 1,
      'name': 'JAISON PETER',
      'email': 'jaison@example.com',
    });

    await tester.binding.setSurfaceSize(const Size(412, 915));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const MapViewScreen(),
      ),
    );

    // Wait for async /map/cards response (avoid pumpAndSettle due to OpenStreetMap tile loading)
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));

    // Verify map API sent auth header and displays YOU pin without auto-opening cards modal
    expect(mockHttp.requestedUrls.any((u) => u.path.endsWith('/map/cards')), isTrue);
    expect(mockHttp.authHeaders.first, equals('Bearer mock-token'));

    expect(find.text('02'), findsOneWidget);
    expect(find.text('YOU (2)'), findsOneWidget);
    expect(find.text('2 cards available nearby'), findsOneWidget);
    expect(find.text('YOU (2 cards)'), findsNothing);
    expect(find.text('Driver'), findsNothing);
    expect(find.text('Web Developer'), findsNothing);

    // Zooming in, zooming out, and panning the map should NOT open the cards modal
    await tester.tap(find.byIcon(Icons.add));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('YOU (2)'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.remove));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('YOU (2)'), findsOneWidget);
    await tester.timedDragFrom(
      const Offset(100, 350),
      const Offset(30, 20),
      const Duration(milliseconds: 600),
    );
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('YOU (2)'), findsOneWidget);
    expect(find.text('YOU (2 cards)'), findsNothing);

    // Modal opens ONLY when clicking the user pin icon
    await tester.tap(find.text('YOU (2)'));
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('YOU (2 cards)'), findsOneWidget);
    expect(find.text('Driver'), findsOneWidget);
    expect(find.text('Web Developer'), findsOneWidget);

    // Closing the modal and zooming out again keeps the modal closed
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('YOU (2 cards)'), findsNothing);

    await tester.tap(find.byIcon(Icons.remove));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.timedDragFrom(
      const Offset(140, 380),
      const Offset(-20, -15),
      const Duration(milliseconds: 600),
    );
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('YOU (2 cards)'), findsNothing);

    // Click user pin again and tap View on the second card ("Web Developer")
    await tester.tap(find.text('YOU (2)'));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.text('View').at(1));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));

    expect(
      mockHttp.requestedUrls.any((u) => u.path.endsWith('/cards/live-work/12')),
      isTrue,
    );
    expect(
      mockHttp.requestedUrls.any((u) => u.path.contains('/cards/multi/')),
      isFalse,
    );

    // Full details + Service Provider profile + "Live" whereabouts badge loaded on CardDetailScreen
    expect(find.byType(CardDetailScreen), findsOneWidget);
    expect(find.text('Live'), findsOneWidget);
    expect(find.text('Live 30s Sync'), findsNothing);
    expect(find.text('Full-stack Flutter and Laravel work available immediately.'), findsWidgets);
    expect(find.text('Service Provider'), findsOneWidget);
    expect(find.text('JAISON PETER'), findsOneWidget);
    expect(find.text('View Profile'), findsOneWidget);
  });
}
