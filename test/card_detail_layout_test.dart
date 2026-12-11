import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:quickmate/card_detail_screen.dart';
import 'package:quickmate/core/app_theme.dart';
import 'package:quickmate/core/storage_service.dart';
import 'package:quickmate/models/card_type.dart';
import 'package:quickmate/models/category_model.dart';
import 'package:quickmate/models/live_work_card_model.dart';
import 'package:quickmate/models/user_model.dart';
import 'package:quickmate/widgets/card_detail_sections.dart';

class _DetailLayoutHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) => _FakeHttpClient();
}

class _FakeHttpClient implements HttpClient {
  @override
  bool autoUncompress = true;

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async => _FakeHttpRequest(url);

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
  @override
  void add(String name, Object value, {bool preserveHeaderCase = false}) {}

  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {}

  @override
  void forEach(void Function(String name, List<String> values) action) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FakeHttpResponse extends Stream<List<int>> implements HttpClientResponse {
  @override
  final int statusCode;
  final List<int> _bytes;

  _FakeHttpResponse(this.statusCode, List<int> bytes) : _bytes = bytes;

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
  HttpClientResponseCompressionState get compressionState =>
      HttpClientResponseCompressionState.notCompressed;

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
  final Uri url;

  _FakeHttpRequest(this.url);

  @override
  final HttpHeaders headers = _FakeHttpHeaders();

  @override
  void add(List<int> data) {}

  @override
  void addError(Object error, [StackTrace? stackTrace]) {}

  @override
  Future addStream(Stream<List<int>> stream) async {}

  @override
  Future<HttpClientResponse> close() async {
    if (url.path.endsWith('/view')) {
      return _FakeHttpResponse(200, utf8.encode(jsonEncode({'status': true, 'data': {'views_count': 1}})));
    }
    if (url.path.contains('/cards/')) {
      return _FakeHttpResponse(404, utf8.encode(jsonEncode({'status': false})));
    }
    // Minimal 1x1 transparent PNG for any image url if needed
    return _FakeHttpResponse(
      200,
      Uint8List.fromList(const [
        0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
        0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
        0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
        0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4,
        0x89, 0x00, 0x00, 0x00, 0x0A, 0x49, 0x44, 0x41,
        0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
        0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00,
        0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE,
        0x42, 0x60, 0x82,
      ]),
    );
  }

  @override
  void write(Object? object) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

void _expectNoClippedText(WidgetTester tester, String text, {Finder? within}) {
  final finder = within != null ? find.descendant(of: within, matching: find.text(text)) : find.text(text);
  expect(finder, findsAtLeastNWidgets(1), reason: 'Expected to find "$text"');
  for (final element in finder.evaluate()) {
    final widget = element.widget as Text;
    if (within != null) {
      expect(widget.overflow, isNot(TextOverflow.ellipsis),
          reason: '"$text" should not use ellipsis truncation');
    }
    final renderObj = element.renderObject;
    expect(renderObj, isA<RenderParagraph>());
    final paragraph = renderObj as RenderParagraph;
    expect(paragraph.didExceedMaxLines, isFalse,
        reason: '"$text" exceeded maxLines and was clipped');
  }
}

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await StorageService.init();
  });

  setUp(() {
    HttpOverrides.global = _DetailLayoutHttpOverrides();
  });

  tearDown(() {
    HttpOverrides.global = null;
  });

  testWidgets('Service View Card displays full price, service area, and available days on 360px screen', (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final serviceCard = LiveWorkCardModel(
      id: 101,
      title: 'Plumbing',
      cardType: 'service',
      cardTypeId: CardType.service.typeId,
      status: 1,
      price: 1000,
      currency: 'INR',
      priceUnit: 'Service',
      serviceArea: 'Thudanganaad',
      availableDays: 'Monday - Saturday',
      location: 'Thudanganaad',
      category: CategoryModel(id: 9, name: 'Others', type: 'service'),
      user: UserModel(id: 5, name: 'Provider Name', isOnline: true),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: CardDetailScreen(card: serviceCard, cardType: 'service'),
      ),
    );
    await tester.pumpAndSettle();

    final quickStats = find.byType(CardQuickStatRow);
    final priceTypeBox = find.byKey(const ValueKey('card_detail_price_type_box'));
    final specsSection = find.byType(CardTypeSpecificationsSection);

    _expectNoClippedText(tester, 'INR 1000 / Service', within: priceTypeBox);
    _expectNoClippedText(tester, 'Others', within: priceTypeBox);
    _expectNoClippedText(tester, 'Others', within: quickStats);
    _expectNoClippedText(tester, 'Thudanganaad', within: quickStats);
    _expectNoClippedText(tester, 'Monday - Saturday', within: quickStats);
    _expectNoClippedText(tester, 'Monday - Saturday', within: specsSection);
    expect(find.text('SERVICE PRICE'), findsOneWidget);
    expect(find.text('SERVICE AREA'), findsOneWidget);
    expect(find.text('AVAILABLE DAYS'), findsOneWidget);
  });

  testWidgets('Freelancer View Card displays full rate range, expertise, and availability in light and dark themes', (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final freelancerCard = LiveWorkCardModel(
      id: 102,
      title: 'Web developer',
      cardType: 'freelancer',
      cardTypeId: CardType.freelancer.typeId,
      status: 1,
      expertiseLevel: 'mid',
      rateType: 'hourly',
      rateMin: 500000,
      rateMax: 2500000,
      availability: 'Full-time Weekdays',
      location: 'Thudanganaad',
      skills: const ['PHP', 'Laravel', 'Flutter'],
      user: UserModel(id: 8, name: 'Jaison Peter', isOnline: true),
    );

    for (final theme in [AppTheme.lightTheme, AppTheme.darkTheme]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: CardDetailScreen(
            key: ValueKey(theme.brightness),
            card: freelancerCard,
            cardType: 'freelancer',
          ),
        ),
      );
      await tester.pumpAndSettle();

      final quickStats = find.byType(CardQuickStatRow);
      final priceTypeBox = find.byKey(const ValueKey('card_detail_price_type_box'));
      final specsSection = find.byType(CardTypeSpecificationsSection);

      _expectNoClippedText(tester, '₹500000 – ₹2500000/hr', within: priceTypeBox);
      _expectNoClippedText(tester, 'Mid-Level (3-5 yrs)', within: priceTypeBox);
      _expectNoClippedText(tester, 'Mid-Level (3-5 yrs)', within: quickStats);
      _expectNoClippedText(tester, 'Full-time Weekdays', within: quickStats);
      _expectNoClippedText(tester, 'HOURLY', within: quickStats);
      _expectNoClippedText(tester, '₹500000 – ₹2500000/hr', within: specsSection);
      expect(find.text('RATE / PRICING'), findsOneWidget);
      expect(find.text('EXPERTISE'), findsNWidgets(2));
    }
  });

  testWidgets('CardQuickStatRow adapts cleanly between narrow mobile (360px) and wide (640px) viewports without clipping', (tester) async {
    final businessCard = LiveWorkCardModel(
      id: 103,
      title: 'Corner Cafe & Roastery',
      cardType: 'business',
      cardTypeId: CardType.business.typeId,
      businessType: 'Specialty Coffee & Bakery',
      industry: 'Food & Beverage',
      workingHoursDisplay: 'Mon-Sat 9:00 AM - 6:00 PM',
    );

    for (final width in [360.0, 640.0]) {
      await tester.binding.setSurfaceSize(Size(width, 600));
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: CardQuickStatRow(
                card: businessCard,
                cardType: CardType.business,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final quickStats = find.byType(CardQuickStatRow);
      _expectNoClippedText(tester, 'Specialty Coffee & Bakery', within: quickStats);
      _expectNoClippedText(tester, 'Food & Beverage', within: quickStats);
      _expectNoClippedText(tester, 'Mon-Sat 9:00 AM - 6:00 PM', within: quickStats);
    }

    await tester.binding.setSurfaceSize(null);
  });
}
