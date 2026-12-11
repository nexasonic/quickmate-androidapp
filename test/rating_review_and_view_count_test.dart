import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quickmate/card_detail_screen.dart';
import 'package:quickmate/core/storage_service.dart';
import 'package:quickmate/models/card_type.dart';
import 'package:quickmate/models/live_work_card_model.dart';
import 'package:quickmate/models/user_model.dart';
import 'package:quickmate/user_public_profile_screen.dart';
import 'package:quickmate/widgets/discover_card_widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _TestHttpOverrides extends HttpOverrides {
  int viewCalls = 0;
  int serverViews = 0;
  final List<Map<String, dynamic>> viewBodies = [];

  @override
  HttpClient createHttpClient(SecurityContext? context) => _FakeHttpClient(this);
}

class _FakeHttpClient implements HttpClient {
  final _TestHttpOverrides config;
  _FakeHttpClient(this.config);

  @override
  bool autoUncompress = true;

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async => _FakeHttpRequest(method, url, config);

  @override
  Future<HttpClientRequest> getUrl(Uri url) => openUrl('GET', url);

  @override
  Future<HttpClientRequest> postUrl(Uri url) => openUrl('POST', url);

  @override
  void close({bool force = false}) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FakeHttpHeaders implements HttpHeaders {
  final Map<String, String> values = {};

  @override
  void add(String name, Object value, {bool preserveHeaderCase = false}) {
    values[name.toLowerCase()] = value.toString();
  }

  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {
    values[name.toLowerCase()] = value.toString();
  }

  @override
  void forEach(void Function(String name, List<String> values) action) {
    values.forEach((k, v) => action(k, [v]));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FakeHttpResponse extends Stream<List<int>> implements HttpClientResponse {
  @override
  final int statusCode;
  final List<int> _bytes;

  _FakeHttpResponse(this.statusCode, String body) : _bytes = utf8.encode(body);

  @override
  int get contentLength => _bytes.length;

  @override
  final HttpHeaders headers = _FakeHttpHeaders();

  @override
  bool get isRedirect => false;

  @override
  bool get persistentConnection => false;

  @override
  String get reasonPhrase => 'OK';

  @override
  List<RedirectInfo> get redirects => const [];

  @override
  HttpClientResponseCompressionState get compressionState => HttpClientResponseCompressionState.notCompressed;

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

class _FakeHttpRequest implements HttpClientRequest {
  @override
  final String method;
  final Uri url;
  final _TestHttpOverrides config;
  final Completer<HttpClientResponse> _done = Completer<HttpClientResponse>();
  final BytesBuilder _bodyBytes = BytesBuilder();

  _FakeHttpRequest(this.method, this.url, this.config);

  @override
  final HttpHeaders headers = _FakeHttpHeaders();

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
  void add(List<int> data) => _bodyBytes.add(data);

  @override
  Future<void> addStream(Stream<List<int>> stream) async {
    await for (final chunk in stream) {
      _bodyBytes.add(chunk);
    }
  }

  @override
  Future<HttpClientResponse> close() async {
    final bodyStr = utf8.decode(_bodyBytes.takeBytes(), allowMalformed: true);
    final payload = _handleRequest(method, url, bodyStr);
    final response = _FakeHttpResponse(200, payload);
    if (!_done.isCompleted) {
      _done.complete(response);
    }
    return response;
  }

  String _handleRequest(String method, Uri url, String bodyStr) {
    final path = url.path;
    if (path.endsWith('/cards/view') && method == 'POST') {
      config.viewCalls++;
      final decoded = jsonDecode(bodyStr) as Map<String, dynamic>;
      config.viewBodies.add(decoded);
      if (config.viewCalls == 1) {
        config.serverViews = 1;
      }
      return jsonEncode({
        'success': true,
        'message': 'View recorded.',
        'data': {
          'incremented': config.viewCalls == 1,
          'views': config.serverViews,
          'views_count': config.serverViews,
        },
      });
    }
    if (path.contains('/cards/live-work/77')) {
      return jsonEncode({
        'success': true,
        'data': {
          'id': 77,
          'card_type_id': CardType.liveWork.typeId,
          'card_type': 'live_work',
          'title': 'Driver',
          'description': 'Good driver',
          'status': 1,
          'views_count': config.serverViews,
          'rating': 0,
          'reviews_count': 0,
          'reviews': <dynamic>[],
          'user': {
            'id': 5,
            'name': 'Ajitha P R',
            'rating': 0,
            'reviews_count': 0,
          },
        },
      });
    }
    if (path.contains('/users/5/profile')) {
      return jsonEncode({
        'success': true,
        'data': {
          'id': 5,
          'name': 'MUSICAFE',
          'account_type': 'Business',
          'is_verified': false,
          'rating': 0,
          'reviews_count': 0,
          'reviews': <dynamic>[],
          'profile': {'location': 'Thudanganaad'},
          'skills': <dynamic>[],
          'experiences': <dynamic>[],
          'educations': <dynamic>[],
          'medias': <dynamic>[],
        },
      });
    }
    return jsonEncode({'success': true, 'data': []});
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

void main() {
  late _TestHttpOverrides mockHttp;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await StorageService.reloadForTest();
    mockHttp = _TestHttpOverrides();
    HttpOverrides.global = mockHttp;
  });

  tearDown(() {
    HttpOverrides.global = null;
  });

  test('UserModel and LiveWorkCardModel default unreviewed ratings/counts to 0', () {
    final user = UserModel.fromJson({
      'id': 10,
      'name': 'Zero Reviews User',
    });
    expect(user.rating, 0.0);
    expect(user.reviewsCount, 0);

    final card = LiveWorkCardModel.fromJson({
      'id': 20,
      'title': 'Driver',
      'card_type_id': 1,
      'views_count': 1,
      'rating': 5.0,
      'reviews_count': 0,
      'reviews': <dynamic>[],
      'user': {'id': 10, 'name': 'Zero Reviews User'},
    });
    expect(card.rating, 0.0);
    expect(card.reviewsCount, 0);
    expect(card.viewsCount, 1);
    expect(card.user?.rating, 0.0);
    expect(card.user?.reviewsCount, 0);
  });

  testWidgets('DiscoverCardWidgets displays 0.0 rating when card has zero reviews', (tester) async {
    await tester.binding.setSurfaceSize(const Size(900, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final zeroUser = UserModel(id: 5, name: 'Ajitha P R', rating: 0.0, reviewsCount: 0);
    final serviceCard = LiveWorkCardModel(
      id: 101,
      title: 'House Cleaning',
      cardType: 'service',
      cardTypeId: CardType.service.typeId,
      rating: 0.0,
      reviewsCount: 0,
      user: zeroUser,
    );
    final businessCard = LiveWorkCardModel(
      id: 102,
      title: 'Fresh Mart',
      cardType: 'business',
      cardTypeId: CardType.business.typeId,
      rating: 0.0,
      reviewsCount: 0,
      user: zeroUser,
    );

    final transportCard = LiveWorkCardModel(
      id: 103,
      title: 'Swift Cab',
      cardType: 'transport',
      cardTypeId: CardType.transport.typeId,
      transportType: 'passenger',
      vehicleMake: 'Maruti',
      vehicleModel: 'Swift',
      passengerCapacity: 4,
      rating: 0.0,
      reviewsCount: 0,
      user: zeroUser,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: Column(
              children: [
                DiscoverCardDispatcher(
                  card: serviceCard,
                  onTap: () {},
                  onBookmarkTap: () {},
                ),
                const SizedBox(height: 16),
                DiscoverCardDispatcher(
                  card: businessCard,
                  onTap: () {},
                  onBookmarkTap: () {},
                ),
                const SizedBox(height: 16),
                DiscoverCardDispatcher(
                  card: transportCard,
                  onTap: () {},
                  onBookmarkTap: () {},
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('5.0'), findsNothing);
    expect(find.textContaining('0.0'), findsAtLeastNWidgets(3));
    expect(find.text('Ajitha P R'), findsNWidgets(2));
  });

  test('LiveWorkCardModel parses string rating and card_reviews_count fallback for transport', () {
    final transport = LiveWorkCardModel.fromJson({
      'id': 88,
      'card_type': 'transport',
      'card_type_id': CardType.transport.typeId,
      'title': 'Swift',
      'rating': '4.7',
      'card_reviews_count': 6,
      'user': {'id': 9, 'name': 'Ramesh', 'is_verified': true},
    });
    expect(transport.rating, 4.7);
    expect(transport.reviewsCount, 6);
    expect(transport.user?.name, 'Ramesh');
    expect(transport.user?.isVerified, isTrue);
  });

  testWidgets('DiscoverTransportCard shows owner name, rating, fallback label, and top banner media', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final ratedTransport = LiveWorkCardModel(
      id: 201,
      title: 'Swift',
      cardType: 'transport',
      cardTypeId: CardType.transport.typeId,
      transportType: 'passenger',
      vehicleMake: 'maruti',
      vehicleModel: 'swift',
      passengerCapacity: 4,
      price: 14,
      priceType: 'per_km',
      location: 'Thodupuzha',
      useLiveLocation: true,
      features: const ['AC'],
      rating: 4.8,
      reviewsCount: 12,
      user: UserModel(id: 21, name: 'Suresh Travels', isVerified: true),
    );
    final noUserTransport = LiveWorkCardModel(
      id: 202,
      title: 'Mini Truck',
      cardType: 'transport',
      cardTypeId: CardType.transport.typeId,
      transportType: 'cargo',
      cargoSize: '1.5 Ton',
      rating: 0.0,
      reviewsCount: 0,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              SizedBox(
                width: 310,
                height: 338,
                child: DiscoverCardDispatcher(
                  card: ratedTransport,
                  onTap: () {},
                  onBookmarkTap: () {},
                ),
              ),
              const SizedBox(height: 16),
              DiscoverCardDispatcher(
                card: noUserTransport,
                onTap: () {},
                onBookmarkTap: () {},
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Suresh Travels'), findsOneWidget);
    expect(find.byIcon(Icons.verified_rounded), findsOneWidget);
    expect(find.text(' 4.8 (12)'), findsOneWidget);
    expect(find.text('Vehicle Owner'), findsOneWidget);
    expect(find.text(' 0.0 (0)'), findsOneWidget);

    final boundedCard = find.byType(DiscoverTransportCard).first;
    final boundedMediaClip = find.descendant(of: boundedCard, matching: find.byType(ClipRRect)).first;
    final clipWidget = tester.widget<ClipRRect>(boundedMediaClip);
    expect(clipWidget.borderRadius, const BorderRadius.vertical(top: Radius.circular(20)));
    final mediaRect = tester.getRect(boundedMediaClip);
    final cardRect = tester.getRect(boundedCard);
    expect(mediaRect.top - cardRect.top, closeTo(1.0, 2.0));
    expect(mediaRect.width, closeTo(cardRect.width, 3.0));
  });

  testWidgets('CardDetailScreen records view with viewer_key and shows 0.0 (0 reviews)', (tester) async {
    final initialCard = LiveWorkCardModel(
      id: 77,
      title: 'Driver',
      cardType: 'live_work',
      cardTypeId: CardType.liveWork.typeId,
      rating: 0.0,
      reviewsCount: 0,
      user: UserModel(id: 5, name: 'Ajitha P R', rating: 0.0, reviewsCount: 0),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: CardDetailScreen(card: initialCard, cardType: 'live-work'),
      ),
    );
    await tester.pumpAndSettle();

    expect(mockHttp.viewCalls, 1);
    expect(mockHttp.viewBodies.first['card_type'], CardType.liveWork.typeId);
    expect(mockHttp.viewBodies.first['card_id'], 77);
    expect((mockHttp.viewBodies.first['viewer_key']?.toString() ?? '').isNotEmpty, isTrue);
    expect(find.textContaining('5.0'), findsNothing);
    expect(find.textContaining('1 review'), findsNothing);
    expect(find.text('0.0 (0 Reviews)'), findsAtLeastNWidgets(1));
  });

  testWidgets('UserPublicProfileScreen displays 0.0 rating and 0 reviews when unreviewed', (tester) async {
    final user = UserModel(id: 5, name: 'MUSICAFE', rating: 0.0, reviewsCount: 0);

    await tester.pumpWidget(
      MaterialApp(
        home: UserPublicProfileScreen(user: user),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('5.0'), findsNothing);
    expect(find.textContaining('1 review'), findsNothing);
    expect(find.text('0.0 (0 Reviews)'), findsOneWidget);
    expect(find.text('0.0 ★'), findsOneWidget);
    expect(find.text('Based on 0 user Reviews'), findsOneWidget);
  });
}
