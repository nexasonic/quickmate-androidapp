import 'dart:async';
import 'package:flutter/material.dart';
import 'card_detail_screen.dart';
import 'core/app_dialogs.dart';
import 'core/app_language.dart';
import 'core/app_theme.dart';
import 'discover_screen.dart';
import 'chat_list_screen.dart';
import 'map_view_screen.dart';
import 'profile_screen.dart';
import 'my_cards_screen.dart';
import 'models/card_type.dart';
import 'models/category_model.dart';
import 'models/live_work_card_model.dart';
import 'models/user_model.dart';
import 'services/announcement_service.dart';
import 'services/auth_service.dart';
import 'services/chat_notification_service.dart';
import 'services/chat_service.dart';
import 'services/live_work_service.dart';
import 'services/presence_service.dart';
import 'services/profile_service.dart';
import 'widgets/discover_card_widgets.dart';

class HomeScreen extends StatefulWidget {
  final int initialIndex;

  const HomeScreen({
    super.key,
    this.initialIndex = 0,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  static const Duration _tabStaleDuration = Duration(seconds: 30);

  late int _selectedIndex;
  late final Set<int> _activatedTabs = {widget.initialIndex};
  final Map<int, DateTime> _tabLastRefreshed = {};

  UserModel? _currentUser;
  List<LiveWorkCardModel> _liveWorks = [];
  List<LiveWorkCardModel> _services = [];
  List<LiveWorkCardModel> _transports = [];
  List<LiveWorkCardModel> _jobs = [];
  List<LiveWorkCardModel> _freelancers = [];
  List<LiveWorkCardModel> _businesses = [];
  List<CategoryModel> _categories = [];
  CategoryModel? _selectedCategory;
  CardType _selectedDiscoverType = CardType.liveWork;
  bool _isLoading = true;
  bool _hasLoadedInitialHome = false;
  bool _hasPromptedRoleSelection = false;
  bool _startupPromptsFinished = false;
  bool _isAnnouncementCheckInFlight = false;
  int? _checkedAnnouncementForUserId;
  double? _lastLoadedLat;
  double? _lastLoadedLng;
  Timer? _unreadChatTimer;

  final GlobalKey<DiscoverScreenState> _discoverKey = GlobalKey<DiscoverScreenState>();
  final GlobalKey<MyCardsScreenState> _myCardsKey = GlobalKey<MyCardsScreenState>();
  final GlobalKey<MapViewScreenState> _mapKey = GlobalKey<MapViewScreenState>();
  final GlobalKey<ProfileScreenState> _profileKey = GlobalKey<ProfileScreenState>();

  final TextEditingController _homeSearchController = TextEditingController();
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _selectedIndex = widget.initialIndex;
    _loadData();
    PresenceService.locationNotifier.addListener(_onLocationUpdated);
    _unreadChatTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      _refreshUnreadChatCount();
      if (mounted && _liveWorks.any((c) => !c.isVisiblePublicly)) {
        setState(() {
          _liveWorks.removeWhere((c) => !c.isVisiblePublicly);
        });
      }
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ChatNotificationService.startListening(context, false);
        ChatNotificationService.markAppNavigationReady();
        _initializeDevicePermissionsAndGps();
      }
    });
  }

  Future<void> _initializeDevicePermissionsAndGps() async {
    try {
      final gpsEnabled = await PresenceService.ensureDeviceGpsEnabled(context: context);
      if (!mounted) return;
      PresenceService.startPeriodicPing();
      await ChatNotificationService.requestPermissions();
      if (!mounted || !gpsEnabled) return;
      await PresenceService.promptBackgroundLocationIfNeeded(context: context);
    } finally {
      if (mounted) {
        _startupPromptsFinished = true;
        _maybeShowPendingAnnouncement();
      }
    }
  }

  Future<void> _maybeShowPendingAnnouncement() async {
    if (!mounted ||
        !_startupPromptsFinished ||
        !_hasLoadedInitialHome ||
        _selectedIndex != 0 ||
        _isAnnouncementCheckInFlight ||
        !AuthService.isLoggedIn()) {
      return;
    }

    final user = _currentUser ?? AuthService.getStoredUser();
    if (user == null || !user.roleSelected) {
      return;
    }

    if (_checkedAnnouncementForUserId == user.id) {
      return;
    }

    _isAnnouncementCheckInFlight = true;
    _checkedAnnouncementForUserId = user.id;

    try {
      final announcement = await AnnouncementService.fetchPending();
      if (!mounted || announcement == null || _selectedIndex != 0) {
        return;
      }

      await AppDialogs.showAnnouncementModal(
        context,
        announcement: announcement,
        onAcknowledge: () => AnnouncementService.acknowledge(announcement.id),
      );
    } finally {
      _isAnnouncementCheckInFlight = false;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshUnreadChatCount();
      if (mounted && _hasLoadedInitialHome) {
        _refreshHomeFeedInBackground();
      }
      ChatNotificationService.checkForNewMessages();
      ChatNotificationService.consumePendingNotificationNavigation();
      PresenceService.ensureDeviceGpsEnabled(context: context).then((enabled) {
        if (enabled && mounted) {
          PresenceService.startPeriodicPing();
        }
      });
    }
  }

  void _onLocationUpdated() {
    if (!mounted) return;
    setState(() {});

    final locData = PresenceService.locationNotifier.value;
    if (_hasLoadedInitialHome &&
        locData.hasExactGps &&
        _lastLoadedLat != null &&
        _lastLoadedLng != null) {
      final movedKm = calculateDistanceKm(
        lat1: _lastLoadedLat,
        lon1: _lastLoadedLng,
        lat2: locData.latitude,
        lon2: locData.longitude,
      );
      if (movedKm != null && movedKm >= 0.5) {
        _refreshHomeFeedInBackground();
      }
    }
  }

  Future<void> _refreshHomeFeedInBackground() async {
    final lat = PresenceService.currentLatitude;
    final lng = PresenceService.currentLongitude;
    _lastLoadedLat = lat;
    _lastLoadedLng = lng;

    final homeData = await LiveWorkService.fetchHomeData(
      lat: lat,
      lng: lng,
      liveWorksOnly: false,
    );
    if (!mounted) return;

    setState(() {
      _liveWorks = homeData['live_works'] as List<LiveWorkCardModel>? ?? [];
      _services = homeData['services'] as List<LiveWorkCardModel>? ?? [];
      _transports = homeData['transports'] as List<LiveWorkCardModel>? ?? [];
      _jobs = homeData['jobs'] as List<LiveWorkCardModel>? ?? [];
      _freelancers = homeData['freelancers'] as List<LiveWorkCardModel>? ?? [];
      _businesses = homeData['businesses'] as List<LiveWorkCardModel>? ?? [];
      _categories = homeData['categories'] as List<CategoryModel>? ?? [];
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _unreadChatTimer?.cancel();
    ChatNotificationService.stopListening();
    PresenceService.locationNotifier.removeListener(_onLocationUpdated);
    _homeSearchController.dispose();
    super.dispose();
  }

  Future<void> _refreshUnreadChatCount() async {
    if (!AuthService.isLoggedIn()) {
      ChatService.resetUnreadCount();
      return;
    }
    await ChatService.fetchUnreadCount();
  }

  void _performSearch() {
    final query = _homeSearchController.text.trim();
    final bool wasActivated = _activatedTabs.contains(1);
    setState(() {
      _searchQuery = query;
      _activatedTabs.add(1);
      _selectedIndex = 1; // Switch to Discover tab for search results
      _tabLastRefreshed[1] = DateTime.now();
    });

    if (wasActivated) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _discoverKey.currentState?.setSearchQuery(query);
      });
    }
  }

  void _openDiscoverType(CardType type, {CategoryModel? category}) {
    final bool wasActivated = _activatedTabs.contains(1);
    setState(() {
      _selectedDiscoverType = type;
      if (category != null) _selectedCategory = category;
      _activatedTabs.add(1);
      _selectedIndex = 1;
      _tabLastRefreshed[1] = DateTime.now();
    });

    if (wasActivated) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _discoverKey.currentState?.selectCardType(type, category: category);
      });
    }
  }

  bool _shouldRefreshTab(int index) {
    final last = _tabLastRefreshed[index];
    return last == null || DateTime.now().difference(last) >= _tabStaleDuration;
  }

  void _onTabSelected(int index) {
    final bool isFirstActivation = !_activatedTabs.contains(index);
    setState(() {
      _activatedTabs.add(index);
      _selectedIndex = index;
    });

    if (index == 0) {
      if (!AuthService.isLoggedIn()) {
        _currentUser = null;
        _checkedAnnouncementForUserId = null;
      } else {
        final latestUser = AuthService.getStoredUser();
        if (latestUser != null && latestUser.id != _currentUser?.id) {
          _currentUser = latestUser;
          _checkedAnnouncementForUserId = null;
        }
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _maybeShowPendingAnnouncement();
        }
      });
    }

    if (isFirstActivation) {
      _tabLastRefreshed[index] = DateTime.now();
      return;
    }

    if (!_shouldRefreshTab(index) && !(index == 1 && _searchQuery.isNotEmpty)) {
      return;
    }

    _tabLastRefreshed[index] = DateTime.now();
    switch (index) {
      case 0:
        _loadData();
        break;
      case 1:
        if (_searchQuery.isNotEmpty) {
          _discoverKey.currentState?.setSearchQuery(_searchQuery);
        } else {
          _discoverKey.currentState?.refresh();
        }
        break;
      case 2:
        _myCardsKey.currentState?.refresh();
        break;
      case 3:
        _mapKey.currentState?.refresh();
        break;
      case 4:
        _profileKey.currentState?.refresh();
        break;
    }
  }

  Future<void> _loadData() async {
    PresenceService.restoreCachedLocation();

    if (!_hasLoadedInitialHome) {
      setState(() {
        _isLoading = true;
      });
    }

    _currentUser = AuthService.getStoredUser();
    final double lat = PresenceService.currentLatitude;
    final double lng = PresenceService.currentLongitude;
    _lastLoadedLat = lat;
    _lastLoadedLng = lng;

    final homeFuture = LiveWorkService.fetchHomeData(
      lat: lat,
      lng: lng,
      liveWorksOnly: false,
    );
    final profileFuture = AuthService.isLoggedIn()
        ? ProfileService.fetchUserProfile()
        : Future<UserModel?>.value(_currentUser);
    final unreadFuture = _refreshUnreadChatCount();

    final results = await Future.wait<dynamic>([homeFuture, profileFuture, unreadFuture]);

    if (!mounted) return;

    final homeData = results[0] as Map<String, dynamic>;
    final profile = results[1] as UserModel?;

    _tabLastRefreshed[0] = DateTime.now();
    setState(() {
      _currentUser = profile ?? _currentUser;
      _liveWorks = homeData['live_works'] as List<LiveWorkCardModel>? ?? [];
      _services = homeData['services'] as List<LiveWorkCardModel>? ?? [];
      _transports = homeData['transports'] as List<LiveWorkCardModel>? ?? [];
      _jobs = homeData['jobs'] as List<LiveWorkCardModel>? ?? [];
      _freelancers = homeData['freelancers'] as List<LiveWorkCardModel>? ?? [];
      _businesses = homeData['businesses'] as List<LiveWorkCardModel>? ?? [];
      _categories = homeData['categories'] as List<CategoryModel>? ?? [];
      _isLoading = false;
      _hasLoadedInitialHome = true;
    });

    if (AuthService.isLoggedIn() &&
        _currentUser != null &&
        !_currentUser!.roleSelected &&
        !_hasPromptedRoleSelection) {
      _hasPromptedRoleSelection = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _showRoleSelectionDialog();
        }
      });
    } else if (AuthService.isLoggedIn() &&
        _currentUser != null &&
        _currentUser!.roleSelected) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _maybeShowPendingAnnouncement();
        }
      });
    }
  }

  Future<void> _showRoleSelectionDialog() async {
    String selectedRole = 'normal';
    bool isSaving = false;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (dialogCtx, setModalState) {
          final primaryDark = AppTheme.primary(dialogCtx);

          Widget buildRoleTile({
            required String value,
            required IconData icon,
            required String title,
            required String desc,
          }) {
            final bool selected = selectedRole == value;
            return InkWell(
              onTap: isSaving ? null : () => setModalState(() => selectedRole = value),
              borderRadius: BorderRadius.circular(14),
              child: Container(
                padding: const EdgeInsets.all(12),
                margin: const EdgeInsets.only(bottom: 10),
                decoration: BoxDecoration(
                  color: selected ? primaryDark.withValues(alpha: 0.08) : AppTheme.subtleBackground(dialogCtx),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: selected ? primaryDark : AppTheme.border(dialogCtx),
                    width: selected ? 1.6 : 1,
                  ),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 18,
                      backgroundColor: selected ? primaryDark : AppTheme.border(dialogCtx),
                      child: Icon(icon, color: Colors.white, size: 18),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                              color: AppTheme.textPrimary(dialogCtx),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            desc,
                            style: TextStyle(fontSize: 12, color: AppTheme.textSecondary(dialogCtx)),
                          ),
                        ],
                      ),
                    ),
                    if (selected) Icon(Icons.check_circle_rounded, color: primaryDark, size: 20),
                  ],
                ),
              ),
            );
          }

          return PopScope(
            canPop: false,
            child: AlertDialog(
              backgroundColor: AppTheme.surface(dialogCtx),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
              title: Text(
                context.tr('choose_account_type'),
                style: TextStyle(fontWeight: FontWeight.bold, color: AppTheme.textPrimary(dialogCtx)),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.tr('choose_account_type_desc'),
                      style: TextStyle(fontSize: 13, color: AppTheme.textSecondary(dialogCtx)),
                    ),
                    const SizedBox(height: 14),
                    buildRoleTile(
                      value: 'normal',
                      icon: Icons.person_outline_rounded,
                      title: context.tr('role_client_title'),
                      desc: context.tr('role_client_desc'),
                    ),
                    buildRoleTile(
                      value: 'freelancer',
                      icon: Icons.handyman_outlined,
                      title: context.tr('role_freelancer_title'),
                      desc: context.tr('role_freelancer_desc'),
                    ),
                    buildRoleTile(
                      value: 'business',
                      icon: Icons.storefront_outlined,
                      title: context.tr('role_business_title'),
                      desc: context.tr('role_business_desc'),
                    ),
                  ],
                ),
              ),
              actions: [
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primaryDark,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      padding: const EdgeInsets.symmetric(vertical: 13),
                    ),
                    onPressed: isSaving
                        ? null
                        : () async {
                            setModalState(() => isSaving = true);
                            final res = await AuthService.selectAccountRole(selectedRole);
                            if (!dialogCtx.mounted) return;
                            if (res.success) {
                              Navigator.pop(dialogCtx);
                              if (mounted) {
                                _loadData();
                              }
                            } else {
                              setModalState(() => isSaving = false);
                              AppDialogs.showToastModal(
                                dialogCtx,
                                message: res.message,
                                icon: Icons.error_outline_rounded,
                                iconColor: Colors.redAccent,
                              );
                            }
                          },
                    child: isSaving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : Text(
                            context.tr('confirm_continue'),
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  List<LiveWorkCardModel> get _displayedLiveWorks {
    List<LiveWorkCardModel> list = _liveWorks.where((c) => c.isVisiblePublicly).toList();
    if (_selectedCategory != null) {
      list = list.where((c) => c.category?.id == _selectedCategory!.id).toList();
    }
    list.sort((a, b) {
      final userLat = PresenceService.currentLatitude;
      final userLng = PresenceService.currentLongitude;

      double getDist(LiveWorkCardModel card) {
        if (card.distanceKm != null && card.distanceKm! > 0) return card.distanceKm!;
        if (card.latitude != null && card.longitude != null) {
          final d = calculateDistanceKm(lat1: userLat, lon1: userLng, lat2: card.latitude, lon2: card.longitude);
          if (d != null) return d;
        }
        return 999999.0;
      }

      return getDist(a).compareTo(getDist(b));
    });
    return list.take(6).toList(); // Show only nearest 6 cards max
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background(context),
      body: IndexedStack(
        index: _selectedIndex,
        children: [
          _buildOriginalHomeView(),
          _activatedTabs.contains(1)
              ? DiscoverScreen(
                  key: _discoverKey,
                  initialCardType: _selectedDiscoverType,
                  initialCategory: _selectedCategory,
                  initialSearch: _searchQuery,
                )
              : const SizedBox.shrink(),
          _activatedTabs.contains(2)
              ? MyCardsScreen(key: _myCardsKey)
              : const SizedBox.shrink(),
          _activatedTabs.contains(3)
              ? MapViewScreen(key: _mapKey)
              : const SizedBox.shrink(),
          _activatedTabs.contains(4)
              ? ProfileScreen(key: _profileKey)
              : const SizedBox.shrink(),
        ],
      ),
      bottomNavigationBar: _buildBottomNavBar(),
    );
  }

  Future<void> _toggleBookmark(LiveWorkCardModel card) async {
    if (!AuthService.isLoggedIn()) {
      AppDialogs.showLoginRequiredModal(
        context,
        message: context.tr('sign_in_to_save_favorites'),
        onLoginSuccess: _loadData,
      );
      return;
    }

    final bool newFavoriteState = !card.isFavorite;

    setState(() {
      card.isFavorite = newFavoriteState;
    });

    final response = await LiveWorkService.toggleSavedCard(
      card.id,
      cardType: card.resolvedCardTypeInt,
    );

    if (!mounted) return;

    if (response.success) {
      AppDialogs.showSuccessModal(
        context,
        title: newFavoriteState ? context.tr('saved_to_favorites') : context.tr('removed_from_favorites'),
        message: newFavoriteState
            ? context.tr('added_to_saved_cards')
            : context.tr('removed_from_saved_cards'),
        icon: newFavoriteState ? Icons.favorite_rounded : Icons.favorite_border_rounded,
        iconColor: newFavoriteState ? Colors.redAccent : Colors.grey,
      );
    } else {
      setState(() {
        card.isFavorite = !newFavoriteState;
      });
      AppDialogs.showSuccessModal(
        context,
        title: context.tr('error'),
        message: response.message.isNotEmpty ? response.message : context.tr('failed_update_favorites'),
        icon: Icons.error_outline_rounded,
        iconColor: Colors.redAccent,
      );
    }
  }

  Widget _buildChatIconButton(Color primaryDark) {
    return HomeChatIconButton(
      iconColor: primaryDark,
      onPressed: () async {
        await Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => const ChatListScreen()),
        );
        if (mounted) {
          _refreshUnreadChatCount();
        }
      },
    );
  }

  Widget _buildOriginalHomeView() {
    final primaryDark = AppTheme.primary(context);
    final userName = _currentUser?.name ?? context.tr('welcome_guest');
    final avatarUrl = _currentUser?.avatarUrl;

    return SafeArea(
      child: RefreshIndicator(
        onRefresh: _loadData,
        color: const Color(0xFF094943),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          userName,
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.textPrimary(context),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Row(
                          children: [
                            Icon(Icons.location_on_outlined, size: 16, color: AppTheme.textSecondary(context)),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                context.tr('nearby_live_works'),
                                style: TextStyle(color: AppTheme.textSecondary(context)),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Row(
                    children: [
                      _buildChatIconButton(primaryDark),
                      const SizedBox(width: 8),
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: AppTheme.surface(context),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppTheme.border(context)),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: AppTheme.isDark(context) ? 0.2 : 0.05),
                              blurRadius: 10,
                            ),
                          ],
                        ),
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            Icon(Icons.notifications_none_outlined, color: AppTheme.textPrimary(context), size: 20),
                            Positioned(
                              top: 8,
                              right: 8,
                              child: Container(
                                width: 7,
                                height: 7,
                                decoration: const BoxDecoration(
                                  color: Colors.redAccent,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: avatarUrl != null && avatarUrl.isNotEmpty
                            ? Image.network(
                                avatarUrl,
                                width: 42,
                                height: 42,
                                fit: BoxFit.cover,
                                errorBuilder: (context, error, stackTrace) => Container(
                                  width: 42,
                                  height: 42,
                                  color: primaryDark,
                                  child: const Icon(Icons.person, color: Colors.white, size: 20),
                                ),
                              )
                            : Container(
                                width: 42,
                                height: 42,
                                color: primaryDark,
                                child: const Icon(Icons.person, color: Colors.white, size: 20),
                              ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 25),

              // Search Bar (Workable)
              Container(
                padding: const EdgeInsets.only(left: 16, right: 6, top: 4, bottom: 4),
                decoration: BoxDecoration(
                  color: AppTheme.surface(context),
                  borderRadius: BorderRadius.circular(25),
                  border: Border.all(color: AppTheme.border(context)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: AppTheme.isDark(context) ? 0.2 : 0.05),
                      blurRadius: 10,
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Icon(Icons.search, color: AppTheme.textSecondary(context)),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _homeSearchController,
                        style: TextStyle(color: AppTheme.textPrimary(context)),
                        onChanged: (text) {
                          setState(() {});
                        },
                        onSubmitted: (_) => _performSearch(),
                        decoration: InputDecoration(
                          hintText: context.tr('search_cards_placeholder'),
                          hintStyle: TextStyle(color: AppTheme.textSecondary(context), fontSize: 14),
                          border: InputBorder.none,
                          isDense: true,
                        ),
                      ),
                    ),
                    if (_homeSearchController.text.isNotEmpty)
                      GestureDetector(
                        onTap: () {
                          _homeSearchController.clear();
                          setState(() {
                            _searchQuery = '';
                          });
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: Icon(Icons.clear, color: AppTheme.textSecondary(context), size: 20),
                        ),
                      ),
                    const SizedBox(width: 4),
                    GestureDetector(
                      onTap: _performSearch,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                        decoration: BoxDecoration(
                          color: primaryDark,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.search, color: Colors.white, size: 16),
                            const SizedBox(width: 4),
                            Text(
                              context.tr('search'),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 25),

              // Banner
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppTheme.isDark(context) ? const Color(0xFF042F2E) : const Color(0xFF094943),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppTheme.border(context)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            context.tr('live_work_market'),
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            context.tr('explore_realtime_services'),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 15),
                          ElevatedButton(
                            onPressed: () => _onTabSelected(1),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF0D9488),
                              foregroundColor: Colors.white,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                              padding: const EdgeInsets.symmetric(horizontal: 20),
                            ),
                            child: Text(
                              context.tr('discover'),
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.business_center_outlined, size: 70, color: Colors.white24),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // Quick Card-Type Icons Strip (All 6 Types, Live Work first)
              SizedBox(
                height: 44,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  itemCount: CardType.discoverOrder.length,
                  itemBuilder: (context, index) {
                    final type = CardType.discoverOrder[index];
                    return GestureDetector(
                      onTap: () => _openDiscoverType(type),
                      child: Container(
                        margin: const EdgeInsets.only(right: 8, top: 2, bottom: 2),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                        decoration: BoxDecoration(
                          color: type.lightBgColor,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: type.accentColor.withValues(alpha: 0.3)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(type.icon, size: 15, color: type.accentColor),
                            const SizedBox(width: 6),
                            Text(
                              type.trPluralLabel(context),
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: type.accentColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 22),

              // Categories Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    context.tr('popular_categories'),
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textPrimary(context),
                    ),
                  ),
                  TextButton(
                    onPressed: () => _onTabSelected(1),
                    child: Row(
                      children: [
                        Text(context.tr('view_all'), style: TextStyle(color: AppTheme.textSecondary(context))),
                        Icon(Icons.chevron_right, size: 16, color: AppTheme.textSecondary(context)),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // Horizontal Scrollable Workable Categories
              if (_categories.isNotEmpty)
                SizedBox(
                  height: 38,
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    itemCount: _categories.length + 1,
                    itemBuilder: (context, index) {
                      if (index == 0) {
                        final bool isAllSelected = _selectedCategory == null;
                        return GestureDetector(
                          onTap: () {
                            setState(() {
                              _selectedCategory = null;
                            });
                          },
                          child: Container(
                            margin: const EdgeInsets.only(right: 8),
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                            decoration: BoxDecoration(
                              color: isAllSelected ? primaryDark : AppTheme.surface(context),
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: isAllSelected ? primaryDark : AppTheme.border(context),
                              ),
                            ),
                            child: Text(
                              context.tr('all'),
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: isAllSelected ? Colors.white : AppTheme.textPrimary(context),
                              ),
                            ),
                          ),
                        );
                      }

                      final cat = _categories[index - 1];
                      final bool isSelected = _selectedCategory?.id == cat.id;

                      return GestureDetector(
                        onTap: () {
                          setState(() {
                            _selectedCategory = isSelected ? null : cat;
                          });
                        },
                        child: Container(
                          margin: const EdgeInsets.only(right: 8),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          decoration: BoxDecoration(
                            color: isSelected ? primaryDark : AppTheme.surface(context),
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: isSelected ? primaryDark : AppTheme.border(context),
                            ),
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
                    },
                  ),
                ),
              const SizedBox(height: 25),

              // Live Work Grid Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    _selectedCategory != null
                        ? '${context.tr('nearest')} ${_selectedCategory!.trName(context)}'
                        : context.tr('nearest_live_works'),
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textPrimary(context),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Service Cards Grid (Only 6 Cards)
              if (_isLoading)
                Padding(
                  padding: const EdgeInsets.all(40),
                  child: Center(
                    child: CircularProgressIndicator(color: primaryDark),
                  ),
                )
              else if (_displayedLiveWorks.isEmpty)
                Container(
                  padding: const EdgeInsets.all(30),
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: AppTheme.surface(context),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppTheme.border(context)),
                  ),
                  child: Column(
                    children: [
                      Icon(Icons.business_center_outlined, size: 48, color: AppTheme.textSecondary(context)),
                      const SizedBox(height: 12),
                      Text(
                        context.tr('no_live_work_cards'),
                        style: TextStyle(color: AppTheme.textSecondary(context), fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                )
              else
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: _displayedLiveWorks.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    childAspectRatio: 0.72,
                    crossAxisSpacing: 14,
                    mainAxisSpacing: 14,
                  ),
                  itemBuilder: (context, index) {
                    final item = _displayedLiveWorks[index];
                    return GestureDetector(
                      onTap: () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => CardDetailScreen(
                              card: item,
                              cardType: item.canonicalCardTypeSlug,
                            ),
                          ),
                        );
                        _loadData();
                      },
                      child: _buildLiveWorkCard(item),
                    );
                  },
                ),
              if (!_isLoading) ...[
                _buildHomeTypePreviewSection(CardType.service, context.tr('section_services_near_you'), _services),
                _buildHomeTypePreviewSection(CardType.transport, context.tr('section_transport_near_you'), _transports),
                _buildHomeTypePreviewSection(CardType.job, context.tr('section_jobs_opportunities'), _jobs),
                _buildHomeTypePreviewSection(CardType.freelancer, context.tr('section_freelancers_hire'), _freelancers),
                _buildHomeTypePreviewSection(CardType.business, context.tr('section_local_businesses'), _businesses),
              ],
              const SizedBox(height: 80),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHomeTypePreviewSection(
    CardType type,
    String title,
    List<LiveWorkCardModel> items,
  ) {
    final visible = items.where((c) => c.isVisiblePublicly).toList();
    if (visible.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 26),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Row(
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: type.lightBgColor,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(type.icon, size: 15, color: type.accentColor),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textPrimary(context),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            TextButton(
              onPressed: () => _openDiscoverType(type),
              child: Text(
                context.tr('view_all'),
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.bold,
                  color: type.accentColor,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: (type == CardType.freelancer || type == CardType.liveWork) ? 245 : 275,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: visible.length.clamp(0, 6),
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final item = visible[index];
              final isCompactGridTile = type == CardType.freelancer || type == CardType.liveWork;
              final dispatcher = DiscoverCardDispatcher(
                card: item,
                onTap: () async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => CardDetailScreen(
                        card: item,
                        cardType: item.canonicalCardTypeSlug,
                      ),
                    ),
                  );
                  if (mounted) _loadData();
                },
                onBookmarkTap: () => _toggleBookmark(item),
              );
              return SizedBox(
                width: isCompactGridTile ? 195 : 310,
                child: isCompactGridTile
                    ? dispatcher
                    : SingleChildScrollView(
                        physics: const NeverScrollableScrollPhysics(),
                        child: dispatcher,
                      ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildLiveWorkCard(LiveWorkCardModel item) {
    final primaryDark = AppTheme.primary(context);
    final image = item.thumbnailUrl ?? (item.images.isNotEmpty ? item.images.first : null);
    final isOnline = item.user?.isOnline ?? item.isActive;
    final userName = item.user?.name ?? item.title;

    return Container(
      decoration: BoxDecoration(
        color: AppTheme.surface(context),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: AppTheme.isDark(context) ? 0.2 : 0.05),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
        border: Border.all(color: AppTheme.border(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Image with Online / Offline Badge
          Stack(
            children: [
              ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                child: image != null && image.isNotEmpty
                    ? Image.network(
                        image,
                        height: 90,
                        width: double.infinity,
                        fit: BoxFit.cover,
                        cacheWidth: 600,
                        errorBuilder: (context, error, stackTrace) => Container(
                          height: 90,
                          color: AppTheme.subtleBackground(context),
                          child: Icon(Icons.work_outline, color: AppTheme.textSecondary(context)),
                        ),
                      )
                    : Container(
                        height: 90,
                        color: AppTheme.subtleBackground(context),
                        child: Icon(Icons.work_outline, color: AppTheme.textSecondary(context)),
                      ),
              ),

              // Top Left Online / Offline Tag
              Positioned(
                top: 8,
                left: 8,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: isOnline ? const Color(0xFF10B981) : const Color(0xFF334155).withValues(alpha: 0.9),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        isOnline ? context.tr('online') : item.getTrFormattedLastSeen(context),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Bookmark Heart on Top Right of Image
              Positioned(
                top: 8,
                right: 8,
                child: GestureDetector(
                  onTap: () => _toggleBookmark(item),
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: AppTheme.surface(context).withValues(alpha: 0.9),
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.08),
                          blurRadius: 6,
                        ),
                      ],
                    ),
                    child: Icon(
                      item.isFavorite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                      size: 16,
                      color: item.isFavorite ? Colors.red : AppTheme.textPrimary(context),
                    ),
                  ),
                ),
              ),
            ],
          ),

          // Body Content
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Worker Name + Verified Badge
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              userName.toUpperCase(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 11.5,
                                color: AppTheme.textPrimary(context),
                                letterSpacing: 0.3,
                              ),
                            ),
                          ),
                          if (item.user?.isVerified == true) ...[
                            const SizedBox(width: 4),
                            const Icon(Icons.check_circle_rounded, color: Color(0xFF10B981), size: 13),
                          ],
                        ],
                      ),
                      const SizedBox(height: 2),

                      // Rating & Reviews directly under User Name + Category Subtitle
                      Row(
                        children: [
                          const Icon(Icons.star_rounded, size: 12, color: Color(0xFFFFB800)),
                          const SizedBox(width: 2),
                          Text(
                            item.rating.toStringAsFixed(1),
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 10,
                              color: AppTheme.textPrimary(context),
                            ),
                          ),
                          const SizedBox(width: 2),
                          Text(
                            ' (${item.reviewsCount})',
                            style: TextStyle(
                              fontSize: 9,
                              color: AppTheme.textSecondary(context),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              '• ${item.category?.trName(context) ?? context.tr('driving')}',
                              style: TextStyle(
                                fontSize: 9.5,
                                color: AppTheme.textSecondary(context),
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),

                      // Task Title Pill Box
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                        decoration: BoxDecoration(
                          color: AppTheme.isDark(context) ? const Color(0xFF134E4A) : const Color(0xFFE6F4F1),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: AppTheme.isDark(context) ? const Color(0xFF115E59) : const Color(0xFFC7F3E2),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.bolt_rounded,
                              size: 11,
                              color: AppTheme.isDark(context) ? const Color(0xFF2DD4BF) : primaryDark,
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                item.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.bold,
                                  color: AppTheme.isDark(context) ? const Color(0xFF2DD4BF) : primaryDark,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 4),

                      // Card Updated Time Subtitle
                      Row(
                        children: [
                          Icon(Icons.access_time_rounded, size: 10, color: AppTheme.textSecondary(context)),
                          const SizedBox(width: 3),
                          Text(
                            item.getTrFormattedTimeAgo(context),
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.textSecondary(context),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),

                      // Location & Calculated Distance
                      Row(
                        children: [
                          Icon(
                            Icons.location_on_outlined,
                            size: 11,
                            color: AppTheme.isDark(context) ? const Color(0xFF2DD4BF) : const Color(0xFF094943),
                          ),
                          const SizedBox(width: 3),
                          Expanded(
                            child: Text(
                              item.getTrLocationSummary(context, PresenceService.currentLatitude, PresenceService.currentLongitude),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 9,
                                color: AppTheme.isDark(context) ? const Color(0xFF2DD4BF) : const Color(0xFF094943),
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),

                  // Price Tag Pill Badge under Location
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: (item.price == null || item.price == 0)
                          ? (AppTheme.isDark(context) ? const Color(0xFF78350F) : const Color(0xFFFEF3C7))
                          : (AppTheme.isDark(context) ? const Color(0xFF064E3B) : const Color(0xFFDCFCE7)),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: (item.price == null || item.price == 0)
                            ? (AppTheme.isDark(context) ? const Color(0xFF92400E) : const Color(0xFFFDE68A))
                            : (AppTheme.isDark(context) ? const Color(0xFF047857) : const Color(0xFFBBF7D0)),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          (item.price == null || item.price == 0)
                              ? Icons.handshake_outlined
                              : Icons.payments_outlined,
                          size: 11,
                          color: (item.price == null || item.price == 0)
                              ? (AppTheme.isDark(context) ? const Color(0xFFFDE68A) : const Color(0xFF92400E))
                              : (AppTheme.isDark(context) ? const Color(0xFF86EFAC) : const Color(0xFF166534)),
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            item.getTrFormattedPrice(context),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 9.5,
                              color: (item.price == null || item.price == 0)
                                  ? (AppTheme.isDark(context) ? const Color(0xFFFDE68A) : const Color(0xFF92400E))
                                  : (AppTheme.isDark(context) ? const Color(0xFF86EFAC) : const Color(0xFF166534)),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomNavBar() {
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.surface(context),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: AppTheme.isDark(context) ? 0.3 : 0.06),
            blurRadius: 20,
            offset: const Offset(0, -4),
          ),
        ],
        border: Border(top: BorderSide(color: AppTheme.border(context), width: 0.5)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              Expanded(child: _buildNavItem(0, Icons.home_rounded, context.tr('home'))),
              Expanded(child: _buildNavItem(1, Icons.explore_rounded, context.tr('discover'), filledIcon: Icons.explore)),
              Expanded(child: _buildNavItem(2, Icons.grid_view_outlined, context.tr('my_cards'), filledIcon: Icons.grid_view_rounded)),
              Expanded(child: _buildNavItem(3, Icons.map_outlined, context.tr('map'), filledIcon: Icons.map_rounded)),
              Expanded(child: _buildNavItem(4, Icons.person_outline_rounded, context.tr('profile'), filledIcon: Icons.person_rounded)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem(int index, IconData icon, String label, {IconData? filledIcon}) {
    final bool isActive = _selectedIndex == index;
    final activeColor = AppTheme.primary(context);
    final inactiveColor = AppTheme.textSecondary(context);

    return InkWell(
      onTap: () => _onTabSelected(index),
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isActive && filledIcon != null)
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: activeColor,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  filledIcon,
                  size: 18,
                  color: Colors.white,
                ),
              )
            else
              Icon(
                icon,
                size: 22,
                color: isActive ? activeColor : inactiveColor,
              ),
            const SizedBox(height: 3),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 10,
                color: isActive ? activeColor : inactiveColor,
                fontWeight: isActive ? FontWeight.bold : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Home header chat button that displays an unread message badge when > 0.
class HomeChatIconButton extends StatelessWidget {
  final Color iconColor;
  final VoidCallback onPressed;

  const HomeChatIconButton({
    super.key,
    required this.iconColor,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onPressed,
      child: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: AppTheme.surface(context),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppTheme.border(context)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: AppTheme.isDark(context) ? 0.2 : 0.05),
              blurRadius: 10,
            ),
          ],
        ),
        child: ValueListenableBuilder<int>(
          valueListenable: ChatService.unreadCountNotifier,
          builder: (context, unreadCount, _) {
            final badgeLabel = unreadCount > 99 ? '99+' : '$unreadCount';
            return Stack(
              alignment: Alignment.center,
              clipBehavior: Clip.none,
              children: [
                Icon(
                  Icons.chat_bubble_outline_rounded,
                  color: iconColor,
                  size: 20,
                ),
                if (unreadCount > 0)
                  Positioned(
                    top: 3,
                    right: 3,
                    child: Container(
                      constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                      decoration: BoxDecoration(
                        color: Colors.redAccent,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppTheme.surface(context), width: 1.5),
                      ),
                      child: Center(
                        child: Text(
                          badgeLabel,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                            height: 1.1,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}
