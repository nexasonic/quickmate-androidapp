import '../core/api_config.dart';
import '../core/api_service.dart';
import '../core/storage_service.dart';
import '../models/card_type.dart';
import '../models/category_model.dart';
import '../models/live_work_card_model.dart';

class PaginatedLiveWorkCards {
  final List<LiveWorkCardModel> cards;
  final int currentPage;
  final int lastPage;
  final int total;
  final bool hasMore;

  PaginatedLiveWorkCards({
    required this.cards,
    required this.currentPage,
    required this.lastPage,
    required this.total,
    required this.hasMore,
  });
}

class LiveWorkService {
  static const Duration _categoryCacheTtl = Duration(minutes: 5);
  static final Map<int?, List<CategoryModel>> _categoriesCache = {};
  static final Map<int?, DateTime> _categoriesCacheTimestamp = {};

  /// Clear cached categories (e.g. for tests or manual hard refresh).
  static void clearCategoryCache() {
    _categoriesCache.clear();
    _categoriesCacheTimestamp.clear();
  }

  /// Fetch paginated cards for any [cardType] (defaults to Live Work).
  static Future<PaginatedLiveWorkCards> fetchCardsPaginated({
    CardType cardType = CardType.liveWork,
    String? search,
    int? categoryId,
    String? sort,
    double? lat,
    double? lng,
    double? radiusKm,
    String? transportType,
    int? minSeats,
    String? jobType,
    bool? remoteOnly,
    String? expertiseLevel,
    bool? verifiedOnly,
    int page = 1,
    int perPage = 15,
  }) async {
    final queryParams = <String, String>{
      'page': page.toString(),
      'per_page': perPage.toString(),
    };

    if (search != null && search.trim().isNotEmpty) {
      queryParams['search'] = search.trim();
    }
    if (categoryId != null && categoryId > 0) {
      queryParams['category_id'] = categoryId.toString();
    }
    if (sort != null && sort.isNotEmpty) {
      queryParams['sort'] = sort;
    }
    if (lat != null && lng != null) {
      queryParams['lat'] = lat.toString();
      queryParams['lng'] = lng.toString();
    }
    if (radiusKm != null && radiusKm > 0) {
      queryParams['radius_km'] = radiusKm.toString();
    }
    if (cardType == CardType.transport) {
      if (transportType != null && transportType.isNotEmpty && transportType != 'all') {
        queryParams['transport_type'] = transportType;
      }
      if (minSeats != null && minSeats > 0) {
        queryParams['min_seats'] = minSeats.toString();
      }
    } else if (cardType == CardType.job) {
      if (jobType != null && jobType.isNotEmpty && jobType != 'all') {
        queryParams['job_type'] = jobType;
      }
      if (remoteOnly == true) {
        queryParams['remote'] = '1';
      }
    } else if (cardType == CardType.freelancer) {
      if (expertiseLevel != null && expertiseLevel.isNotEmpty && expertiseLevel != 'all') {
        queryParams['expertise_level'] = expertiseLevel;
      }
      if (remoteOnly == true) {
        queryParams['remote'] = '1';
      }
    } else if (cardType == CardType.business && verifiedOnly == true) {
      queryParams['verified'] = '1';
    }

    final queryString = Uri(queryParameters: queryParams).query;
    final url = '${ApiConfig.cardsBrowse(cardType)}?$queryString';

    final response = await ApiService.get(url, withAuth: true);

    if (response.success && response.data != null) {
      final List list = response.data is List ? response.data : (response.data['data'] ?? []);
      final cards = list
          .map((item) => LiveWorkCardModel.fromJson(item as Map<String, dynamic>))
          .where((card) => card.isVisiblePublicly)
          .toList();

      final meta = response.meta ?? (response.data is Map ? response.data['meta'] : null);
      final currentPage = meta?['current_page'] is int ? meta['current_page'] as int : page;
      final lastPage = meta?['last_page'] is int ? meta['last_page'] as int : 1;
      final total = meta?['total'] is int ? meta['total'] as int : cards.length;
      final bool hasMore = meta?['has_more'] is bool
          ? meta['has_more'] as bool
          : (currentPage < lastPage);

      return PaginatedLiveWorkCards(
        cards: cards,
        currentPage: currentPage,
        lastPage: lastPage,
        total: total,
        hasMore: hasMore,
      );
    }

    return PaginatedLiveWorkCards(
      cards: [],
      currentPage: page,
      lastPage: 1,
      total: 0,
      hasMore: false,
    );
  }

  /// Fetch paginated Live Work cards with metadata (page, lastPage, hasMore).
  static Future<PaginatedLiveWorkCards> fetchLiveWorkCardsPaginated({
    String? search,
    int? categoryId,
    String? sort,
    double? lat,
    double? lng,
    int page = 1,
    int perPage = 15,
  }) =>
      fetchCardsPaginated(
        cardType: CardType.liveWork,
        search: search,
        categoryId: categoryId,
        sort: sort,
        lat: lat,
        lng: lng,
        page: page,
        perPage: perPage,
      );

  /// Fetch paginated Live Work cards with optional search, category, coordinate distance, and sorting.
  static Future<List<LiveWorkCardModel>> fetchLiveWorkCards({
    String? search,
    int? categoryId,
    String? sort,
    double? lat,
    double? lng,
    int page = 1,
  }) async {
    final paginated = await fetchLiveWorkCardsPaginated(
      search: search,
      categoryId: categoryId,
      sort: sort,
      lat: lat,
      lng: lng,
      page: page,
    );
    return paginated.cards;
  }

  /// Fetch full details of a specific card by type and ID, along with not-found / expired status.
  static Future<({LiveWorkCardModel? card, bool notFound})> fetchCardDetailWithStatus(
    int id, {
    String cardType = 'live-work',
  }) async {
    final url = ApiConfig.cardDetail(cardType, id);
    final response = await ApiService.get(url, withAuth: true);
    if (response.success && response.data != null) {
      final map = response.data is Map<String, dynamic> ? response.data : null;
      if (map != null) {
        return (card: LiveWorkCardModel.fromJson(map), notFound: false);
      }
    }
    return (card: null, notFound: response.statusCode == 404);
  }

  /// Fetch full details of a specific card by type and ID.
  static Future<LiveWorkCardModel?> fetchLiveWorkDetails(int id, {String cardType = 'live-work'}) async {
    final result = await fetchCardDetailWithStatus(id, cardType: cardType);
    return result.card;
  }

  /// Fetch aggregated home feed for Live Works and optional other card types.
  static Future<Map<String, dynamic>> fetchHomeData({
    double? lat,
    double? lng,
    bool liveWorksOnly = true,
  }) async {
    final queryParams = <String, String>{
      if (liveWorksOnly) 'live_works_only': '1',
      if (lat != null && lng != null) ...{
        'lat': lat.toString(),
        'lng': lng.toString(),
      },
    };
    final url = queryParams.isEmpty
        ? ApiConfig.home
        : '${ApiConfig.home}?${Uri(queryParameters: queryParams).query}';

    final response = await ApiService.get(url, withAuth: true);

    List<LiveWorkCardModel> parseList(dynamic raw) {
      if (raw is! List) return <LiveWorkCardModel>[];
      return raw
          .map((item) => LiveWorkCardModel.fromJson(item as Map<String, dynamic>))
          .where((card) => card.isVisiblePublicly)
          .toList();
    }

    if (response.success && response.data != null) {
      final data = response.data as Map<String, dynamic>;

      final liveWorks = parseList(data['live_works']);
      final List categoriesList = data['categories'] ?? [];
      final categories = categoriesList.map((item) => CategoryModel.fromJson(item as Map<String, dynamic>)).toList();

      final stats = data['stats'] as Map<String, dynamic>? ?? {};

      return {
        'live_works': liveWorks,
        'services': parseList(data['services']),
        'transports': parseList(data['transports']),
        'jobs': parseList(data['jobs']),
        'freelancers': parseList(data['freelancers']),
        'businesses': parseList(data['businesses']),
        'categories': categories,
        'stats': stats,
      };
    }

    return {
      'live_works': <LiveWorkCardModel>[],
      'services': <LiveWorkCardModel>[],
      'transports': <LiveWorkCardModel>[],
      'jobs': <LiveWorkCardModel>[],
      'freelancers': <LiveWorkCardModel>[],
      'businesses': <LiveWorkCardModel>[],
      'categories': <CategoryModel>[],
      'stats': {},
    };
  }

  /// Fetch saved cards across all types (or filtered to [cardType]).
  static Future<List<LiveWorkCardModel>> fetchSavedCards({CardType? cardType}) async {
    final typeParam = cardType == null ? 'all' : cardType.typeId.toString();
    final url = '${ApiConfig.savedCards}?card_type=$typeParam';
    final response = await ApiService.get(url, withAuth: true);
    if (response.success && response.data != null) {
      final List list = response.data is List ? response.data : [];
      return list
          .map((item) => LiveWorkCardModel.fromJson(item as Map<String, dynamic>))
          .where((c) => c.isVisiblePublicly)
          .toList();
    }
    return [];
  }

  /// Record a unique card view for any of the 6 card types.
  /// Returns the updated server view count when available.
  static Future<int?> recordCardView(int cardTypeInt, int cardId) async {
    try {
      final viewerKey = await StorageService.getOrCreateGuestViewerKey();
      final response = await ApiService.post(
        ApiConfig.recordView,
        body: {
          'card_type': cardTypeInt,
          'card_id': cardId,
          'viewer_key': viewerKey,
        },
      );
      if (response.success && response.data is Map<String, dynamic>) {
        final data = response.data as Map<String, dynamic>;
        final raw = data['views_count'] ?? data['views'];
        if (raw is int) return raw;
        if (raw is num) return raw.toInt();
        return int.tryParse(raw?.toString() ?? '');
      }
    } catch (_) {}
    return null;
  }

  /// Fetch active categories for [type] (defaults to Live Work: type 1), with 5-minute memory cache.
  static Future<List<CategoryModel>> fetchCategories({
    int? type = CategoryModel.typeLiveWork,
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh) {
      final cached = _categoriesCache[type];
      final cachedAt = _categoriesCacheTimestamp[type];
      if (cached != null &&
          cachedAt != null &&
          DateTime.now().difference(cachedAt) < _categoryCacheTtl) {
        return List<CategoryModel>.from(cached);
      }
    }

    final url = type != null ? '${ApiConfig.categories}?type=$type' : ApiConfig.categories;
    final response = await ApiService.get(url, withAuth: true);

    if (response.success && response.data != null) {
      final List list = response.data is List ? response.data : [];
      final categories = list
          .map((item) => CategoryModel.fromJson(item as Map<String, dynamic>))
          .toList();
      final filtered = type != null
          ? categories.where((c) => c.matchesType(type)).toList()
          : categories;
      _categoriesCache[type] = filtered;
      _categoriesCacheTimestamp[type] = DateTime.now();
      return List<CategoryModel>.from(filtered);
    }
    return [];
  }

  /// Bookmark or unbookmark a card (card_type 1=LiveWork, 2=Service, 3=Job, 4=Freelancer, 5=Business, 6=Transport).
  static Future<ApiResponse> toggleSavedCard(int cardId, {int cardType = 1}) async {
    final response = await ApiService.post(
      ApiConfig.toggleSavedCard,
      body: {
        'card_type': cardType,
        'card_id': cardId,
      },
    );
    return response;
  }

  /// Add a review for a user/card in the database.
  static Future<ApiResponse> addReview({
    required int ownerUserId,
    int cardId = 0,
    int cardTypeInt = 1,
    required double rating,
    required String review,
  }) async {
    final response = await ApiService.post(
      ApiConfig.addUserReview(ownerUserId),
      body: {
        'rating': rating.round(),
        'review': review,
        'card_type': cardId > 0 ? cardTypeInt : 0,
        if (cardId > 0) 'card_id': cardId,
      },
    );
    return response;
  }
}
