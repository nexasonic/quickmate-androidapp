import 'dart:async';
import 'package:flutter/material.dart';
import 'card_detail_screen.dart';
import 'chat_detail_screen.dart';
import 'chat_list_screen.dart';
import 'core/app_dialogs.dart';
import 'core/app_language.dart';
import 'core/app_theme.dart';
import 'models/card_type.dart';
import 'models/category_model.dart';
import 'models/live_work_card_model.dart';
import 'models/user_model.dart';
import 'services/ads_service.dart';
import 'services/auth_service.dart';
import 'services/live_work_service.dart';
import 'services/presence_service.dart';
import 'widgets/discover_card_widgets.dart';
import 'widgets/user_avatar.dart';

class DiscoverScreen extends StatefulWidget {
  final CardType initialCardType;
  final CategoryModel? initialCategory;
  final String? initialSearch;

  const DiscoverScreen({
    super.key,
    this.initialCardType = CardType.liveWork,
    this.initialCategory,
    this.initialSearch,
  });

  @override
  State<DiscoverScreen> createState() => DiscoverScreenState();
}

class _DiscoverTypeFeedState {
  List<CategoryModel> categories = [];
  CategoryModel? selectedCategory;
  List<LiveWorkCardModel> cards = [];
  String sort = 'Nearest';
  bool isLoading = true;
  bool isLoadingMore = false;
  bool hasMore = true;
  int currentPage = 1;
  bool hasLoadedOnce = false;

  // Type-specific filters
  String transportType = 'all'; // all | passenger | cargo
  int? minSeats; // passenger min seats
  String jobType = 'all'; // all | full_time | part_time | contract | freelance | internship
  String expertiseLevel = 'all'; // all | junior | mid | senior | expert
  bool remoteOnly = false;
  bool verifiedOnly = false;
}

class DiscoverScreenState extends State<DiscoverScreen> {
  final TextEditingController _searchController = TextEditingController();
  late final PageController _pageController;
  final Map<CardType, GlobalKey> _pillKeys = {
    for (final t in CardType.discoverOrder) t: GlobalKey(),
  };
  final Map<CardType, _DiscoverTypeFeedState> _tabStates = {
    for (final t in CardType.discoverOrder) t: _DiscoverTypeFeedState(),
  };
  final Map<CardType, ScrollController> _scrollControllers = {};

  Timer? _debounceTimer;
  Timer? _expiryPruneTimer;

  late CardType _activeType;
  bool _showSortBottomSheet = false;
  UserModel? _currentUser;

  final List<String> _sortOptions = const [
    'Nearest',
    'Top Rated',
    'Price: Low to High',
    'Price: High to Low',
  ];

  Future<void> refresh() => _fetchCardsForType(_activeType);

  void setSearchQuery(String query) {
    if (_searchController.text != query) {
      _searchController.text = query;
      _searchController.selection = TextSelection.fromPosition(
        TextPosition(offset: _searchController.text.length),
      );
    }
    _fetchCardsForType(_activeType);
  }

  /// Switch Discover tab programmatically (used by Home quick-type icons).
  void selectCardType(
    CardType type, {
    CategoryModel? category,
    String? search,
  }) {
    final targetIdx = CardType.discoverOrder.indexOf(type);
    if (targetIdx < 0) return;

    final state = _tabStates[type]!;
    if (category != null) {
      state.selectedCategory = category;
    }
    if (search != null) {
      _searchController.text = search;
    }

    if (_activeType != type) {
      setState(() {
        _activeType = type;
      });
      _pageController.animateToPage(
        targetIdx,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
      _scrollActivePillIntoView(type);
    }

    if (!state.hasLoadedOnce || category != null || search != null) {
      _loadTabInitial(type);
    }
  }

  @override
  void initState() {
    super.initState();
    _activeType = widget.initialCardType;
    final initialIndex = CardType.discoverOrder.indexOf(_activeType).clamp(0, CardType.discoverOrder.length - 1);
    _pageController = PageController(initialPage: initialIndex);

    for (final type in CardType.discoverOrder) {
      final controller = ScrollController();
      controller.addListener(() => _onTabScroll(type, controller));
      _scrollControllers[type] = controller;
    }

    _tabStates[_activeType]!.selectedCategory = widget.initialCategory;
    if (widget.initialSearch != null && widget.initialSearch!.isNotEmpty) {
      _searchController.text = widget.initialSearch!;
    }
    _currentUser = AuthService.getStoredUser();
    PresenceService.locationNotifier.addListener(_onLocationUpdated);
    _expiryPruneTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!mounted) return;
      bool changed = false;
      for (final st in _tabStates.values) {
        if (st.cards.any((c) => !c.isVisiblePublicly)) {
          st.cards.removeWhere((c) => !c.isVisiblePublicly);
          changed = true;
        }
      }
      if (changed) setState(() {});
    });

    // Only load initial tab on mount (Live Work priority #1)
    _loadTabInitial(_activeType);
  }

  void _onTabScroll(CardType type, ScrollController controller) {
    if (!controller.hasClients || _activeType != type) return;
    final maxScroll = controller.position.maxScrollExtent;
    final currentScroll = controller.position.pixels;
    if (currentScroll >= maxScroll * 0.8) {
      _fetchCardsForType(type, isNextPage: true);
    }
  }

  void _onLocationUpdated() {
    if (mounted) setState(() {});
  }

  @override
  void didUpdateWidget(DiscoverScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    bool shouldFetch = false;

    if (widget.initialCardType != oldWidget.initialCardType) {
      _activeType = widget.initialCardType;
      final idx = CardType.discoverOrder.indexOf(_activeType);
      if (idx >= 0 && _pageController.hasClients) {
        _pageController.jumpToPage(idx);
      }
      shouldFetch = true;
    }

    final st = _tabStates[_activeType]!;
    if (widget.initialCategory != oldWidget.initialCategory) {
      st.selectedCategory = widget.initialCategory;
      shouldFetch = true;
    }

    if (widget.initialSearch != oldWidget.initialSearch) {
      final newSearch = widget.initialSearch ?? '';
      if (_searchController.text != newSearch) {
        _searchController.text = newSearch;
        _searchController.selection = TextSelection.fromPosition(
          TextPosition(offset: _searchController.text.length),
        );
        shouldFetch = true;
      }
    }

    if (shouldFetch) {
      _loadTabInitial(_activeType);
    }
  }

  void _onSearchChanged(String query) {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 400), () {
      if (mounted) {
        _fetchCardsForType(_activeType);
      }
    });
  }

  @override
  void dispose() {
    PresenceService.locationNotifier.removeListener(_onLocationUpdated);
    for (final c in _scrollControllers.values) {
      c.dispose();
    }
    _pageController.dispose();
    _debounceTimer?.cancel();
    _expiryPruneTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _scrollActivePillIntoView(CardType type) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _pillKeys[type]?.currentContext;
      if (ctx != null) {
        Scrollable.ensureVisible(
          ctx,
          alignment: 0.4,
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  Future<void> _loadTabInitial(CardType type) async {
    final state = _tabStates[type]!;
    state.hasLoadedOnce = true;

    final results = await Future.wait([
      LiveWorkService.fetchCategories(type: type.typeId),
      _fetchCardsForType(type),
    ]);
    if (!mounted) return;

    setState(() {
      state.categories = results.first as List<CategoryModel>;
    });
  }

  Future<void> _fetchCardsForType(CardType type, {bool isNextPage = false}) async {
    final state = _tabStates[type]!;
    if (isNextPage) {
      if (state.isLoadingMore || !state.hasMore) return;
      setState(() => state.isLoadingMore = true);
    } else {
      setState(() {
        state.isLoading = true;
        state.currentPage = 1;
        state.hasMore = true;
      });
    }

    String? backendSort;
    if (state.sort == 'Nearest') {
      backendSort = 'nearest';
    } else if (state.sort == 'Top Rated') {
      backendSort = 'rating';
    } else if (state.sort == 'Price: Low to High') {
      backendSort = 'price_low';
    } else if (state.sort == 'Price: High to Low') {
      backendSort = 'price_high';
    }

    final targetPage = isNextPage ? (state.currentPage + 1) : 1;

    final paginated = await LiveWorkService.fetchCardsPaginated(
      cardType: type,
      search: _searchController.text,
      categoryId: state.selectedCategory?.id,
      sort: backendSort,
      lat: PresenceService.currentLatitude,
      lng: PresenceService.currentLongitude,
      transportType: type == CardType.transport ? state.transportType : null,
      minSeats: type == CardType.transport ? state.minSeats : null,
      jobType: type == CardType.job ? state.jobType : null,
      remoteOnly: (type == CardType.job || type == CardType.freelancer) ? state.remoteOnly : null,
      expertiseLevel: type == CardType.freelancer ? state.expertiseLevel : null,
      verifiedOnly: type == CardType.business ? state.verifiedOnly : null,
      page: targetPage,
      perPage: 15,
    );

    if (!mounted) return;

    setState(() {
      final freshCards = paginated.cards.where((c) => c.isVisiblePublicly).toList();
      if (isNextPage) {
        state.cards.addAll(freshCards);
        state.currentPage = paginated.currentPage;
        state.hasMore = paginated.hasMore;
        state.isLoadingMore = false;
      } else {
        state.cards = freshCards;
        state.currentPage = paginated.currentPage;
        state.hasMore = paginated.hasMore;
        state.isLoading = false;
      }
      state.hasLoadedOnce = true;
    });
  }

  Future<void> _toggleBookmark(LiveWorkCardModel card) async {
    if (!AuthService.isLoggedIn()) {
      AppDialogs.showLoginRequiredModal(
        context,
        message: context.tr('sign_in_to_save_favorites'),
        onLoginSuccess: () => _fetchCardsForType(_activeType),
      );
      return;
    }

    final bool newFavoriteState = !card.isFavorite;
    setState(() => card.isFavorite = newFavoriteState);

    final response = await LiveWorkService.toggleSavedCard(
      card.id,
      cardType: card.resolvedCardTypeInt,
    );

    if (!mounted) return;

    if (response.success) {
      AppDialogs.showSuccessModal(
        context,
        title: newFavoriteState
            ? context.tr('saved_to_favorites')
            : context.tr('removed_from_favorites'),
        message: newFavoriteState
            ? context.tr('added_to_saved_cards')
            : context.tr('removed_from_saved_cards'),
        icon: newFavoriteState ? Icons.favorite_rounded : Icons.favorite_border_rounded,
        iconColor: newFavoriteState ? Colors.redAccent : Colors.grey,
      );
    } else {
      setState(() => card.isFavorite = !newFavoriteState);
      AppDialogs.showSuccessModal(
        context,
        title: context.tr('error'),
        message: response.message.isNotEmpty
            ? response.message
            : context.tr('failed_update_favorites'),
        icon: Icons.error_outline_rounded,
        iconColor: Colors.redAccent,
      );
    }
  }

  void _openCardDetail(LiveWorkCardModel item) async {
    await AdsService.maybeShowInterstitial(placement: 'discover_card_detail');
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => CardDetailScreen(
          card: item,
          cardType: item.canonicalCardTypeSlug,
        ),
      ),
    );
    if (mounted) {
      _fetchCardsForType(_activeType);
    }
  }

  void _openCardChat(LiveWorkCardModel item) {
    if (!AuthService.isLoggedIn()) {
      AppDialogs.showLoginRequiredModal(
        context,
        message: context.tr('sign_in_chat_provider'),
        onLoginSuccess: () => _fetchCardsForType(_activeType),
      );
      return;
    }
    if (item.user?.id == null) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ChatDetailScreen(
          targetUserId: item.user!.id,
          card: item,
          chatData: {
            'name': item.businessName ?? item.user!.name,
            'avatar': item.user!.avatarUrl,
            'isOnline': item.user!.isOnline,
            'last_seen': item.user!.lastSeenHuman,
          },
        ),
      ),
    );
  }

  String _getTranslatedSort(String sortOption) {
    switch (sortOption) {
      case 'Nearest':
        return context.tr('sort_nearest');
      case 'Top Rated':
        return context.tr('sort_top_rated');
      case 'Price: Low to High':
        return context.tr('sort_price_low_high');
      case 'Price: High to Low':
        return context.tr('sort_price_high_low');
      default:
        return '${context.tr('sort')}: $sortOption';
    }
  }

  String _getTranslatedSortOptionName(String sortOption) {
    switch (sortOption) {
      case 'Nearest':
        return context.tr('nearest');
      case 'Top Rated':
        return context.tr('top_rated');
      case 'Price: Low to High':
        return context.tr('price_low_high');
      case 'Price: High to Low':
        return context.tr('price_high_low');
      default:
        return sortOption;
    }
  }

  String _typeSubtitle(CardType type) {
    return switch (type) {
      CardType.liveWork => context.tr('find_active_live_works'),
      CardType.service => context.tr('subtitle_service'),
      CardType.transport => context.tr('subtitle_transport'),
      CardType.job => context.tr('subtitle_job'),
      CardType.freelancer => context.tr('subtitle_freelancer'),
      CardType.business => context.tr('subtitle_business'),
    };
  }

  String _typeSectionTitle(CardType type, CategoryModel? selectedCat) {
    if (selectedCat != null) {
      return '${selectedCat.trName(context)} ${type.trPluralLabel(context)}';
    }
    return switch (type) {
      CardType.liveWork => context.tr('recommended_live_works'),
      CardType.service => context.tr('section_services_near_you'),
      CardType.transport => context.tr('section_available_transport'),
      CardType.job => context.tr('section_open_job_listings'),
      CardType.freelancer => context.tr('section_featured_freelancers'),
      CardType.business => context.tr('section_local_businesses'),
    };
  }

  String _searchHintForType(CardType type) {
    return switch (type) {
      CardType.liveWork => context.tr('search_cards_placeholder'),
      CardType.service => context.tr('search_hint_service'),
      CardType.transport => context.tr('search_hint_transport'),
      CardType.job => context.tr('search_hint_job'),
      CardType.freelancer => context.tr('search_hint_freelancer'),
      CardType.business => context.tr('search_hint_business'),
    };
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background(context),
      body: Stack(
        children: [
          SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header + Top Card-Type Switcher Bar (pinned above swipeable PageView)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                  child: _buildHeader(),
                ),
                const SizedBox(height: 12),
                _buildCardTypeSwitcherBar(),
                const SizedBox(height: 4),

                // Horizontal Swipeable PageView for all 6 Card Types
                Expanded(
                  child: PageView.builder(
                    controller: _pageController,
                    itemCount: CardType.discoverOrder.length,
                    onPageChanged: (index) {
                      final nextType = CardType.discoverOrder[index];
                      if (_activeType != nextType) {
                        setState(() {
                          _activeType = nextType;
                          _showSortBottomSheet = false;
                        });
                        _scrollActivePillIntoView(nextType);
                        if (!_tabStates[nextType]!.hasLoadedOnce) {
                          _loadTabInitial(nextType);
                        }
                      }
                    },
                    itemBuilder: (context, index) {
                      final type = CardType.discoverOrder[index];
                      return _buildTypeFeedPage(type);
                    },
                  ),
                ),
              ],
            ),
          ),
          if (_showSortBottomSheet)
            GestureDetector(
              onTap: () => setState(() => _showSortBottomSheet = false),
              child: Container(color: Colors.black.withValues(alpha: 0.3)),
            ),
          if (_showSortBottomSheet)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: _buildSortBottomSheet(),
            ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    final accent = _activeType.accentColor;
    final avatarUrl = _currentUser?.avatarUrl;

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 4,
                children: [
                  Text(
                    context.tr('discover'),
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textPrimary(context),
                      height: 1.1,
                    ),
                  ),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: _activeType.lightBgColor,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: accent.withValues(alpha: 0.35)),
                    ),
                    child: Text(
                      _activeType.trPluralLabel(context),
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: accent,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                _typeSubtitle(_activeType),
                style: TextStyle(
                  fontSize: 12.5,
                  color: AppTheme.textSecondary(context),
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Row(
          children: [
            GestureDetector(
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => const ChatListScreen()),
                );
              },
              child: Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: AppTheme.subtleBackground(context),
                  shape: BoxShape.circle,
                  border: Border.all(color: AppTheme.border(context)),
                ),
                child: Icon(Icons.chat_bubble_outline_rounded, color: accent, size: 19),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: accent.withValues(alpha: 0.45), width: 2),
              ),
              child: UserAvatar(
                imageUrl: avatarUrl,
                radius: 17,
                backgroundColor: accent,
                fallbackIconSize: 17,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildCardTypeSwitcherBar() {
    return SizedBox(
      height: 44,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        itemCount: CardType.discoverOrder.length,
        itemBuilder: (context, index) {
          final type = CardType.discoverOrder[index];
          final bool isSelected = _activeType == type;
          final Color accent = type.accentColor;

          return Container(
            key: _pillKeys[type],
            margin: const EdgeInsets.only(right: 8, top: 2, bottom: 4),
            child: GestureDetector(
              onTap: () {
                if (_activeType != type) {
                  setState(() => _activeType = type);
                  _pageController.animateToPage(
                    index,
                    duration: const Duration(milliseconds: 280),
                    curve: Curves.easeOutCubic,
                  );
                  _scrollActivePillIntoView(type);
                  if (!_tabStates[type]!.hasLoadedOnce) {
                    _loadTabInitial(type);
                  }
                }
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
                decoration: BoxDecoration(
                  color: isSelected ? accent : AppTheme.surface(context),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: isSelected ? accent : AppTheme.border(context),
                    width: isSelected ? 1.5 : 1,
                  ),
                  boxShadow: isSelected
                      ? [
                          BoxShadow(
                            color: accent.withValues(alpha: 0.25),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ]
                      : null,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      type.icon,
                      size: 15,
                      color: isSelected ? Colors.white : accent,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      type.trPluralLabel(context),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                        color: isSelected ? Colors.white : AppTheme.textPrimary(context),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildTypeFeedPage(CardType type) {
    final state = _tabStates[type]!;
    final controller = _scrollControllers[type]!;
    final visibleCards = state.cards.where((c) => c.isVisiblePublicly).toList();
    final accent = type.accentColor;

    return RefreshIndicator(
      onRefresh: () => _fetchCardsForType(type),
      color: accent,
      child: SingleChildScrollView(
        controller: controller,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 120),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildSearchBar(type),
            const SizedBox(height: 14),
            _buildCategoriesScrollRow(type, state),
            const SizedBox(height: 12),
            _buildFiltersAndSortRow(type, state),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    _typeSectionTitle(type, state.selectedCategory),
                    style: TextStyle(
                      fontSize: 17.5,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textPrimary(context),
                      letterSpacing: -0.3,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (state.selectedCategory != null ||
                    state.transportType != 'all' ||
                    state.jobType != 'all' ||
                    state.expertiseLevel != 'all' ||
                    state.remoteOnly ||
                    state.verifiedOnly)
                  GestureDetector(
                    onTap: () {
                      setState(() {
                        state.selectedCategory = null;
                        state.transportType = 'all';
                        state.minSeats = null;
                        state.jobType = 'all';
                        state.expertiseLevel = 'all';
                        state.remoteOnly = false;
                        state.verifiedOnly = false;
                      });
                      _fetchCardsForType(type);
                    },
                    child: Text(
                      context.tr('clear_filter'),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Colors.redAccent,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            if (state.isLoading)
              Padding(
                padding: const EdgeInsets.all(40),
                child: Center(child: CircularProgressIndicator(color: accent)),
              )
            else if (visibleCards.isEmpty)
              Container(
                padding: const EdgeInsets.all(36),
                width: double.infinity,
                decoration: BoxDecoration(
                  color: AppTheme.surface(context),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppTheme.border(context)),
                ),
                child: Column(
                  children: [
                    Icon(type.icon, size: 46, color: accent.withValues(alpha: 0.5)),
                    const SizedBox(height: 12),
                    Text(
                      context.tr('no_cards_match_criteria'),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: AppTheme.textSecondary(context),
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              )
            else
              Column(
                children: [
                  _buildTypeSpecificListOrGrid(type, visibleCards),
                  if (state.isLoadingMore)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 20),
                      child: Center(child: CircularProgressIndicator(color: accent)),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildTypeSpecificListOrGrid(CardType type, List<LiveWorkCardModel> cards) {
    // 2-column grids for Live Work (priority #1) and Freelancer (web avatar-grid style)
    if (type == CardType.liveWork || type == CardType.freelancer) {
      return GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: cards.length,
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          childAspectRatio: type == CardType.liveWork ? 0.72 : 0.55,
          crossAxisSpacing: 14,
          mainAxisSpacing: 14,
        ),
        itemBuilder: (context, index) {
          final item = cards[index];
          return DiscoverCardDispatcher(
            card: item,
            onTap: () => _openCardDetail(item),
            onBookmarkTap: () => _toggleBookmark(item),
            onChatTap: () => _openCardChat(item),
          );
        },
      );
    }

    // Structured full-width cards matching Services, Transport, Jobs & Businesses web cards
    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: cards.length,
      separatorBuilder: (_, _) => const SizedBox(height: 14),
      itemBuilder: (context, index) {
        final item = cards[index];
        return DiscoverCardDispatcher(
          card: item,
          onTap: () => _openCardDetail(item),
          onBookmarkTap: () => _toggleBookmark(item),
          onChatTap: () => _openCardChat(item),
        );
      },
    );
  }

  Widget _buildSearchBar(CardType type) {
    return Container(
      height: 46,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: AppTheme.surface(context),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: AppTheme.isDark(context) ? 0.2 : 0.04),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
        border: Border.all(color: AppTheme.border(context)),
      ),
      child: Row(
        children: [
          Icon(Icons.search_rounded, color: type.accentColor, size: 21),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: _searchController,
              style: TextStyle(color: AppTheme.textPrimary(context), fontSize: 13.5),
              onSubmitted: (_) {
                _debounceTimer?.cancel();
                _fetchCardsForType(type);
              },
              onChanged: _onSearchChanged,
              decoration: InputDecoration(
                hintText: _searchHintForType(type),
                hintStyle: TextStyle(
                  color: AppTheme.textSecondary(context),
                  fontSize: 13,
                ),
                border: InputBorder.none,
                isDense: true,
              ),
            ),
          ),
          if (_searchController.text.isNotEmpty)
            GestureDetector(
              onTap: () {
                _debounceTimer?.cancel();
                _searchController.clear();
                _fetchCardsForType(type);
              },
              child: const Icon(Icons.close, color: Colors.grey, size: 18),
            ),
        ],
      ),
    );
  }

  Widget _buildCategoriesScrollRow(CardType type, _DiscoverTypeFeedState state) {
    final accent = type.accentColor;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          context.tr('categories'),
          style: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.bold,
            color: Color(0xFF64748B),
          ),
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          child: Row(
            children: [
              GestureDetector(
                onTap: () {
                  setState(() => state.selectedCategory = null);
                  _fetchCardsForType(type);
                },
                child: Container(
                  margin: const EdgeInsets.only(right: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: state.selectedCategory == null ? accent : AppTheme.surface(context),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: state.selectedCategory == null ? accent : AppTheme.border(context),
                    ),
                  ),
                  child: Text(
                    context.tr('all'),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: state.selectedCategory == null ? Colors.white : AppTheme.textPrimary(context),
                    ),
                  ),
                ),
              ),
              ...state.categories.map((cat) {
                final bool isSelected = state.selectedCategory?.id == cat.id;
                return GestureDetector(
                  onTap: () {
                    setState(() => state.selectedCategory = isSelected ? null : cat);
                    _fetchCardsForType(type);
                  },
                  child: Container(
                    margin: const EdgeInsets.only(right: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: isSelected ? accent : AppTheme.surface(context),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: isSelected ? accent : AppTheme.border(context)),
                    ),
                    child: Text(
                      cat.trName(context),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                        color: isSelected ? Colors.white : AppTheme.textPrimary(context),
                      ),
                    ),
                  ),
                );
              }),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFiltersAndSortRow(CardType type, _DiscoverTypeFeedState state) {
    final accent = type.accentColor;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Row(
        children: [
          _buildFilterPill(
            icon: Icons.swap_vert_rounded,
            label: _getTranslatedSort(state.sort),
            hasDropdown: true,
            iconColor: accent,
            onTap: () => setState(() => _showSortBottomSheet = !_showSortBottomSheet),
          ),
          if (type == CardType.transport) ...[
            const SizedBox(width: 8),
            for (final opt in [
              ('all', context.tr('all_vehicles')),
              ('passenger', context.tr('passenger')),
              ('cargo', context.tr('cargo')),
            ]) ...[
              _buildQuickChoiceChip(
                label: opt.$2,
                selected: state.transportType == opt.$1,
                accent: accent,
                onTap: () {
                  setState(() {
                    state.transportType = opt.$1;
                    if (opt.$1 != 'passenger') state.minSeats = null;
                  });
                  _fetchCardsForType(type);
                },
              ),
              const SizedBox(width: 6),
            ],
            if (state.transportType == 'passenger')
              for (final seats in const [4, 7]) ...[
                _buildQuickChoiceChip(
                  label: context.trParams('seats_plus', {'count': '$seats'}),
                  selected: state.minSeats == seats,
                  accent: accent,
                  onTap: () {
                    setState(() => state.minSeats = state.minSeats == seats ? null : seats);
                    _fetchCardsForType(type);
                  },
                ),
                const SizedBox(width: 6),
              ],
          ],
          if (type == CardType.job) ...[
            const SizedBox(width: 8),
            _buildQuickChoiceChip(
              label: context.tr('remote_only'),
              selected: state.remoteOnly,
              accent: accent,
              onTap: () {
                setState(() => state.remoteOnly = !state.remoteOnly);
                _fetchCardsForType(type);
              },
            ),
            const SizedBox(width: 6),
            for (final jt in [
              ('full_time', context.tr('full_time')),
              ('part_time', context.tr('part_time')),
              ('contract', context.tr('contract_label')),
            ]) ...[
              _buildQuickChoiceChip(
                label: jt.$2,
                selected: state.jobType == jt.$1,
                accent: accent,
                onTap: () {
                  setState(() => state.jobType = state.jobType == jt.$1 ? 'all' : jt.$1);
                  _fetchCardsForType(type);
                },
              ),
              const SizedBox(width: 6),
            ],
          ],
          if (type == CardType.freelancer) ...[
            const SizedBox(width: 8),
            _buildQuickChoiceChip(
              label: context.tr('remote_friendly'),
              selected: state.remoteOnly,
              accent: accent,
              onTap: () {
                setState(() => state.remoteOnly = !state.remoteOnly);
                _fetchCardsForType(type);
              },
            ),
            const SizedBox(width: 6),
            for (final exp in [
              ('junior', context.tr('junior')),
              ('mid', context.tr('mid_level_short')),
              ('senior', context.tr('senior')),
              ('expert', context.tr('expert')),
            ]) ...[
              _buildQuickChoiceChip(
                label: exp.$2,
                selected: state.expertiseLevel == exp.$1,
                accent: accent,
                onTap: () {
                  setState(() => state.expertiseLevel = state.expertiseLevel == exp.$1 ? 'all' : exp.$1);
                  _fetchCardsForType(type);
                },
              ),
              const SizedBox(width: 6),
            ],
          ],
          if (type == CardType.business) ...[
            const SizedBox(width: 8),
            _buildQuickChoiceChip(
              label: context.tr('verified_stores'),
              selected: state.verifiedOnly,
              accent: accent,
              onTap: () {
                setState(() => state.verifiedOnly = !state.verifiedOnly);
                _fetchCardsForType(type);
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildQuickChoiceChip({
    required String label,
    required bool selected,
    required Color accent,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? accent : AppTheme.surface(context),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: selected ? accent : AppTheme.border(context)),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: selected ? Colors.white : AppTheme.textPrimary(context),
          ),
        ),
      ),
    );
  }

  Widget _buildFilterPill({
    required IconData icon,
    required String label,
    required bool hasDropdown,
    required Color iconColor,
    VoidCallback? onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: AppTheme.surface(context),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppTheme.border(context)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: iconColor),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppTheme.textPrimary(context),
              ),
            ),
            if (hasDropdown) ...[
              const SizedBox(width: 4),
              Icon(Icons.keyboard_arrow_down_rounded, size: 16, color: AppTheme.textSecondary(context)),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildSortBottomSheet() {
    final accent = _activeType.accentColor;
    final state = _tabStates[_activeType]!;

    return Container(
      decoration: BoxDecoration(
        color: AppTheme.surface(context),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: AppTheme.isDark(context) ? 0.4 : 0.12),
            blurRadius: 30,
            offset: const Offset(0, -6),
          ),
        ],
        border: Border.all(color: AppTheme.border(context)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: AppTheme.border(context),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    context.tr('sort_by'),
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textPrimary(context),
                    ),
                  ),
                  GestureDetector(
                    onTap: () => setState(() => _showSortBottomSheet = false),
                    child: const Padding(
                      padding: EdgeInsets.all(4),
                      child: Icon(Icons.close_rounded, size: 22),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Column(
                children: _sortOptions.map((option) {
                  final isSelected = state.sort == option;
                  return InkWell(
                    onTap: () {
                      setState(() {
                        state.sort = option;
                        _showSortBottomSheet = false;
                      });
                      _fetchCardsForType(_activeType);
                    },
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                      margin: const EdgeInsets.only(bottom: 8),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? accent.withValues(alpha: 0.12)
                            : AppTheme.subtleBackground(context),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isSelected ? accent : AppTheme.border(context),
                          width: isSelected ? 1.5 : 1,
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            _getTranslatedSortOptionName(option),
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                              color: isSelected ? accent : AppTheme.textPrimary(context),
                            ),
                          ),
                          Icon(
                            isSelected ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                            color: isSelected ? accent : const Color(0xFF94A3B8),
                            size: 20,
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
