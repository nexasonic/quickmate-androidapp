import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'card_detail_screen.dart';
import 'core/api_service.dart';
import 'core/app_dialogs.dart';
import 'core/app_language.dart';
import 'core/app_theme.dart';
import 'login_screen.dart';
import 'models/card_type.dart';
import 'models/category_model.dart';
import 'models/live_work_card_model.dart';
import 'models/subscription_models.dart';
import 'screens/business_manage_screen.dart';
import 'screens/subscriptions_screen.dart';
import 'services/auth_service.dart';
import 'services/live_work_service.dart';
import 'services/my_live_work_service.dart';
import 'services/presence_service.dart';
import 'services/subscription_service.dart';
import 'widgets/card_type_form_sections.dart';

class CardPhotoItem {
  final int? mediaId;
  final String? networkUrl;
  final File? localFile;
  bool isMain;

  CardPhotoItem({
    this.mediaId,
    this.networkUrl,
    this.localFile,
    this.isMain = false,
  });

  bool get isNetwork => networkUrl != null && networkUrl!.isNotEmpty;
  bool get isLocal => localFile != null;
}

class MyCardsScreen extends StatefulWidget {
  const MyCardsScreen({super.key});

  @override
  State<MyCardsScreen> createState() => MyCardsScreenState();
}

class MyCardsScreenState extends State<MyCardsScreen> {
  int _selectedStatusTab = 0; // 0: All Status, 1: Active, 2: Paused, 3: Expired
  CardType? _selectedTypeTab; // null: All types
  bool _isLoading = true;
  List<LiveWorkCardModel> _allCards = [];
  List<CategoryModel> _categories = [];
  final Map<CardType, List<CategoryModel>> _categoriesByType = {};
  SubscriptionOverview? _subscriptionOverview;
  Timer? _expiryTicker;

  Future<void> refresh() => _loadData();

  List<CardType> get _allowedTypes {
    final user = AuthService.getStoredUser();
    return user?.allowedCardTypes ?? CardType.allowedForAccountType(null);
  }

  /// Resolves the management type of a card while preserving backward
  /// compatibility with legacy Live-Work-only fixtures that lack card_type.
  CardType _resolveManageType(LiveWorkCardModel card) {
    return CardType.tryParse(card.cardTypeId) ??
        CardType.tryParse(card.cardType) ??
        CardType.liveWork;
  }

  List<CardType> get _visibleTypeTabs {
    final set = <CardType>{..._allowedTypes};
    for (final c in _allCards) {
      set.add(_resolveManageType(c));
    }
    return CardType.discoverOrder.where(set.contains).toList();
  }

  @override
  void initState() {
    super.initState();
    _loadData();
    _expiryTicker = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _expiryTicker?.cancel();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
    });

    final initialCategoryType = _selectedTypeTab ?? CardType.liveWork;
    final results = await Future.wait([
      MyLiveWorkService.fetchMyCards(),
      LiveWorkService.fetchCategories(type: initialCategoryType.typeId),
      SubscriptionService.fetchOverview(),
    ]);

    if (!mounted) return;

    final cards = results[0] as List<LiveWorkCardModel>;
    final categories = results[1] as List<CategoryModel>;
    final subOverview = results[2] as SubscriptionOverview?;

    setState(() {
      _allCards = cards;
      _categoriesByType[initialCategoryType] = categories;
      if (initialCategoryType == CardType.liveWork) {
        _categories = categories;
      }
      _subscriptionOverview = subOverview;
      _isLoading = false;
    });
  }

  List<LiveWorkCardModel> get _typeFilteredCards {
    if (_selectedTypeTab == null) return _allCards;
    return _allCards.where((c) => _resolveManageType(c) == _selectedTypeTab).toList();
  }

  List<LiveWorkCardModel> get _filteredCards {
    final base = _typeFilteredCards;
    if (_selectedStatusTab == 1) {
      return base.where((c) => c.isActive && !c.isExpired).toList();
    } else if (_selectedStatusTab == 2) {
      return base.where((c) => c.isPaused && !c.isExpired).toList();
    } else if (_selectedStatusTab == 3) {
      return base.where((c) => c.isExpired).toList();
    }
    return base;
  }

  int _countByTab(int tabIndex) {
    final base = _typeFilteredCards;
    if (tabIndex == 0) return base.length;
    if (tabIndex == 1) return base.where((c) => c.isActive && !c.isExpired).length;
    if (tabIndex == 2) return base.where((c) => c.isPaused && !c.isExpired).length;
    if (tabIndex == 3) return base.where((c) => c.isExpired).length;
    return 0;
  }

  int _countByType(CardType? type) {
    if (type == null) return _allCards.length;
    return _allCards.where((c) => _resolveManageType(c) == type).length;
  }

  Future<void> _toggleStatus(LiveWorkCardModel card) async {
    final manageType = _resolveManageType(card);
    final response = await MyLiveWorkService.toggleCardStatus(
      card.id,
      currentIsActive: card.isActive,
      cardType: manageType,
    );
    if (!mounted) return;
    if (response.success) {
      AppDialogs.showToastModal(
        context,
        message: context.trParams('status_updated_for', {'title': card.title}),
      );
      _loadData();
    } else if (response.isSubscriptionError) {
      _handleSubscriptionResponseError(response);
    } else {
      AppDialogs.showToastModal(
        context,
        message: response.message.isNotEmpty ? response.message : context.tr('failed_update_status'),
        icon: Icons.error_outline_rounded,
        iconColor: Colors.redAccent,
        iconBgColor: const Color(0xFFFEE2E2),
      );
    }
  }

  Future<void> _repostOrUpdateCard(LiveWorkCardModel card) async {
    final manageType = _resolveManageType(card);
    final response = await MyLiveWorkService.bumpCard(card.id, cardType: manageType);
    if (!mounted) return;
    if (response.success) {
      final coinsAwarded = (response.meta?['coins_awarded'] is num)
          ? (response.meta!['coins_awarded'] as num).toInt()
          : 0;
      final baseMsg = context.trParams('card_updated_renewed', {'title': card.title});
      final rewardBadge = coinsAwarded == 1
          ? context.trParams('card_coin_reward_singular', {'count': '$coinsAwarded'})
          : context.trParams('card_coin_reward_plural', {'count': '$coinsAwarded'});
      AppDialogs.showToastModal(
        context,
        message: coinsAwarded > 0
            ? '$baseMsg $rewardBadge'
            : baseMsg,
      );
      _loadData();
    } else if (response.isSubscriptionError) {
      _handleSubscriptionResponseError(response);
    } else {
      AppDialogs.showToastModal(
        context,
        message: response.message.isNotEmpty ? response.message : context.tr('card_renew_failed'),
        icon: Icons.error_outline_rounded,
        iconColor: Colors.redAccent,
        iconBgColor: const Color(0xFFFEE2E2),
      );
    }
  }

  Future<void> _deleteCard(LiveWorkCardModel card) async {
    final manageType = _resolveManageType(card);
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(manageType.isLiveWork
            ? dialogContext.tr('delete_live_work_card')
            : dialogContext.trParams('delete_type_card', {'type': manageType.trLabel(dialogContext)})),
        content: Text(dialogContext.trParams('delete_card_confirm', {'title': card.title})),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(dialogContext.tr('cancel'), style: const TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(dialogContext.tr('delete'), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      final response = await MyLiveWorkService.deleteCard(card.id, cardType: manageType);
      if (!mounted) return;
      if (response.success) {
        AppDialogs.showToastModal(
          context,
          message: context.tr('card_deleted_success'),
        );
        _loadData();
      } else if (response.isSubscriptionError) {
        _handleSubscriptionResponseError(response);
      } else {
        AppDialogs.showToastModal(
          context,
          message: response.message.isNotEmpty ? response.message : context.tr('card_delete_failed'),
          icon: Icons.error_outline_rounded,
          iconColor: Colors.redAccent,
          iconBgColor: const Color(0xFFFEE2E2),
        );
      }
    }
  }

  String _formatBudgetTypeForApi(String display) {
    switch (display) {
      case 'Fixed Price':
        return 'fixed';
      case 'Per Hour':
      case 'Per Day':
        return 'hourly';
      case 'Negotiable':
      default:
        return 'negotiable';
    }
  }

  String? _formatBudgetUnitForApi(String display) {
    switch (display) {
      case 'Per Hour':
        return 'per hour';
      case 'Per Day':
        return 'per day';
      default:
        return null;
    }
  }

  String? _normalizeBudgetType(String? raw, {String? priceUnit}) {
    if (raw == null || raw.isEmpty) return null;
    final lower = raw.trim().toLowerCase();
    final unitLower = (priceUnit ?? '').trim().toLowerCase();
    if (lower == 'fixed' || lower == 'fixed_price' || lower == 'fixed price') {
      return 'Fixed Price';
    } else if (lower == 'per_day' || lower == 'daily' || lower == 'per day' || (lower == 'hourly' && unitLower.contains('day'))) {
      return 'Per Day';
    } else if (lower == 'per_hour' || lower == 'hourly' || lower == 'per hour') {
      return 'Per Hour';
    } else if (lower == 'negotiable') {
      return 'Negotiable';
    }
    return null;
  }

  String _normalizeExpiryTime(String? raw, {int? hours}) {
    if (hours != null && hours > 0) {
      final h = hours.clamp(1, 24);
      if (h <= 1) return '1 hour';
      if (h <= 2) return '2 hours';
      if (h <= 3) return '3 hours';
      if (h <= 6) return '6 hours';
      if (h <= 12) return '12 hours';
      return '24 hours (Default)';
    }
    if (raw == null || raw.isEmpty) return '24 hours (Default)';
    final match = RegExp(r'(\d+)').firstMatch(raw.trim().toLowerCase());
    if (match != null) {
      final parsed = int.tryParse(match.group(1) ?? '');
      if (parsed != null && parsed > 0) {
        final h = parsed.clamp(1, 24);
        if (h <= 1) return '1 hour';
        if (h <= 2) return '2 hours';
        if (h <= 3) return '3 hours';
        if (h <= 6) return '6 hours';
        if (h <= 12) return '12 hours';
        return '24 hours (Default)';
      }
    }
    return '24 hours (Default)';
  }

  static String? _normalizeHttpUrl(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return trimmed;
    }
    return 'https://$trimmed';
  }

  bool _ensureSubscriptionQuota(CardType targetType, {required bool isCreate}) {
    final overview = _subscriptionOverview;
    if (overview == null) return true;

    final active = overview.activeSubscription;
    final usage = overview.usageMap[targetType.snakeSlug];
    if (active == null) {
      AppDialogs.showSubscriptionRequiredModal(
        context,
        isNoSubscription: true,
        message: isCreate
            ? context.trParams('sub_required_create_card', {'type': targetType.trLabel(context)})
            : context.trParams('sub_required_manage_card', {'type': targetType.trLabel(context)}),
        onReturnedFromSubscriptions: _loadData,
      );
      return false;
    }

    if (usage != null && !usage.isUnlimited) {
      if (isCreate && !usage.canCreate) {
        AppDialogs.showSubscriptionRequiredModal(
          context,
          isNoSubscription: false,
          planTitle: active.trTitle,
          used: usage.used,
          limit: usage.limit,
          message: context.trParams('plan_limit_reached_msg', {
            'plan': active.trTitle,
            'limit': '${usage.limit}',
            'label': usage.trLabel,
            'used': '${usage.used}',
          }),
          onReturnedFromSubscriptions: _loadData,
        );
        return false;
      }
      if (!isCreate && usage.isOverLimit) {
        AppDialogs.showSubscriptionRequiredModal(
          context,
          isNoSubscription: false,
          planTitle: active.trTitle,
          used: usage.used,
          limit: usage.limit,
          message: context.trParams('plan_limit_exceeded_msg', {
            'used': '${usage.used}',
            'label': usage.trLabel,
            'plan': active.trTitle,
            'limit': '${usage.limit}',
          }),
          onReturnedFromSubscriptions: _loadData,
        );
        return false;
      }
    }
    return true;
  }

  void _handleSubscriptionResponseError(ApiResponse response) {
    final payload = response.data is Map<String, dynamic>
        ? response.data as Map<String, dynamic>
        : <String, dynamic>{};
    final isNoSub = response.errorCode == 'SUBSCRIPTION_REQUIRED' ||
        payload['reason'] == 'no_subscription';
    AppDialogs.showSubscriptionRequiredModal(
      context,
      isNoSubscription: isNoSub,
      planTitle: payload['plan_title']?.toString(),
      used: (payload['used'] as num?)?.toInt() ?? 0,
      limit: (payload['limit'] as num?)?.toInt() ?? 0,
      message: response.message,
      onReturnedFromSubscriptions: _loadData,
    );
  }

  void _showCardModal({
    LiveWorkCardModel? cardToEdit,
    CardType? initialCardType,
  }) {
    final bool isEditing = cardToEdit != null;
    CardType activeType = isEditing
        ? _resolveManageType(cardToEdit)
        : (initialCardType ?? _selectedTypeTab ?? CardType.liveWork);
    if (!isEditing && !_allowedTypes.contains(activeType)) {
      activeType = CardType.liveWork;
    }

    if (!_ensureSubscriptionQuota(activeType, isCreate: !isEditing)) {
      return;
    }

    final titleController = TextEditingController(
      text: cardToEdit?.businessName?.isNotEmpty == true && activeType == CardType.business
          ? cardToEdit!.businessName!
          : (cardToEdit?.title ?? ''),
    );
    final descController = TextEditingController(text: cardToEdit?.description ?? '');
    final priceController = TextEditingController(
      text: cardToEdit?.price != null && cardToEdit!.price! > 0
          ? (cardToEdit.price! % 1 == 0 ? cardToEdit.price!.toInt().toString() : cardToEdit.price!.toString())
          : '',
    );
    final tagInputController = TextEditingController();

    int? selectedCategoryId = cardToEdit?.category?.id;

    String selectedExpiry = _normalizeExpiryTime(cardToEdit?.availability, hours: cardToEdit?.expiryHours);
    String? selectedBudgetType = _normalizeBudgetType(cardToEdit?.priceType, priceUnit: cardToEdit?.priceUnit);

    final List<String> currentTags = List<String>.from(cardToEdit?.displayTags ?? []);
    final List<CardPhotoItem> modalPhotos = [];
    final List<int> removeImageIds = [];

    final draft = MultiTypeCardDraft(
      location: cardToEdit?.location ?? PresenceService.currentPlaceName,
      latitude: cardToEdit?.latitude ?? PresenceService.currentLatitude,
      longitude: cardToEdit?.longitude ?? PresenceService.currentLongitude,
      workType: cardToEdit?.workType,
      experienceYears: cardToEdit?.experienceYears,
      availableFromDay: cardToEdit?.availableFromDay,
      availableToDay: cardToEdit?.availableToDay,
      availableFromTime: cardToEdit?.availableFromTime,
      availableToTime: cardToEdit?.availableToTime,
      servicePriceUnit: cardToEdit?.priceUnit,
      expiryDays: cardToEdit?.expiryDays,
      transportType: cardToEdit?.transportType,
      vehicleMake: cardToEdit?.vehicleMake,
      vehicleModel: cardToEdit?.vehicleModel,
      passengerCapacity: cardToEdit?.passengerCapacity,
      cargoSize: cardToEdit?.cargoSize,
      useLiveLocation: cardToEdit?.useLiveLocation ?? false,
      transportPriceType: cardToEdit?.priceType,
      jobType: cardToEdit?.jobType,
      salaryType: cardToEdit?.salaryType,
      salaryMin: cardToEdit?.salaryMin,
      salaryMax: cardToEdit?.salaryMax,
      vacancies: cardToEdit?.vacancies,
      experienceRequired: cardToEdit?.experienceRequired,
      educationRequired: cardToEdit?.educationRequired,
      isRemote: cardToEdit?.isRemote ?? false,
      availability: cardToEdit?.availability,
      expertiseLevel: cardToEdit?.expertiseLevel,
      rateType: cardToEdit?.rateType,
      rateMin: cardToEdit?.rateMin,
      rateMax: cardToEdit?.rateMax,
      portfolioUrl: cardToEdit?.portfolioUrl,
      businessType: cardToEdit?.businessType,
      industry: cardToEdit?.industry,
      workingDays: cardToEdit?.workingHours?['days']?.toString(),
      workingHoursText: cardToEdit?.workingHours?['hours']?.toString() ?? cardToEdit?.workingHoursDisplay,
      email: cardToEdit?.email,
      facebook: cardToEdit?.socialLinks['facebook'],
      instagram: cardToEdit?.socialLinks['instagram'],
      linkedin: cardToEdit?.socialLinks['linkedin'],
    );

    if (isEditing) {
      if (cardToEdit.rawMedias.isNotEmpty) {
        for (int i = 0; i < cardToEdit.rawMedias.length && modalPhotos.length < 3; i++) {
          final m = cardToEdit.rawMedias[i];
          final rawId = m['id'];
          final int? mediaId = rawId is int ? rawId : (rawId != null ? int.tryParse(rawId.toString()) : null);
          modalPhotos.add(CardPhotoItem(
            mediaId: mediaId,
            networkUrl: m['url']?.toString(),
            isMain: i == 0,
          ));
        }
      } else {
        final existingUrls = <String>[];
        if (cardToEdit.thumbnailUrl != null && cardToEdit.thumbnailUrl!.isNotEmpty) {
          existingUrls.add(cardToEdit.thumbnailUrl!);
        }
        for (final imgUrl in cardToEdit.images) {
          if (imgUrl.isNotEmpty && !existingUrls.contains(imgUrl)) {
            existingUrls.add(imgUrl);
          }
        }

        for (int i = 0; i < existingUrls.length && modalPhotos.length < 3; i++) {
          modalPhotos.add(CardPhotoItem(
            networkUrl: existingUrls[i],
            isMain: i == 0,
          ));
        }
      }
    }

    bool isSubmitting = false;
    bool triedSubmit = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.90,
      ),
      backgroundColor: AppTheme.surface(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (modalContext, setModalState) {
          Future<void> pickPhoto() async {
            if (modalPhotos.length >= 3) {
              AppDialogs.showToastModal(
                context,
                message: context.tr('max_3_photos'),
                icon: Icons.warning_amber_rounded,
                iconColor: Colors.orange,
                iconBgColor: const Color(0xFFFEF3C7),
              );
              return;
            }
            try {
              final ImagePicker picker = ImagePicker();
              final List<XFile> pickedList = await picker.pickMultiImage(
                maxWidth: 1280,
                maxHeight: 1280,
                imageQuality: 82,
              );
              if (pickedList.isNotEmpty) {
                setModalState(() {
                  for (final file in pickedList) {
                    if (modalPhotos.length >= 3) break;
                    final isFirst = modalPhotos.isEmpty;
                    modalPhotos.add(CardPhotoItem(
                      localFile: File(file.path),
                      isMain: isFirst,
                    ));
                  }
                });
              } else {
                final XFile? picked = await picker.pickImage(
                  source: ImageSource.gallery,
                  maxWidth: 1280,
                  maxHeight: 1280,
                  imageQuality: 82,
                );
                if (picked != null) {
                  setModalState(() {
                    final isFirst = modalPhotos.isEmpty;
                    modalPhotos.add(CardPhotoItem(
                      localFile: File(picked.path),
                      isMain: isFirst,
                    ));
                  });
                }
              }
            } catch (e) {
              debugPrint('Image pick error: $e');
            }
          }

          Future<void> switchCreateType(CardType nextType) async {
            if (isEditing || activeType == nextType) return;
            setModalState(() {
              activeType = nextType;
              selectedCategoryId = null;
              triedSubmit = false;
            });
            if (_categoriesByType[nextType] == null || _categoriesByType[nextType]!.isEmpty) {
              final loaded = await LiveWorkService.fetchCategories(type: nextType.typeId);
              if (mounted) {
                setState(() {
                  _categoriesByType[nextType] = loaded;
                  if (nextType == CardType.liveWork) {
                    _categories = loaded;
                  }
                });
              }
              if (modalContext.mounted) {
                setModalState(() {});
              }
            }
          }

          void addTagFromInput() {
            final t = tagInputController.text.trim().replaceAll(',', '');
            final maxTags = activeType == CardType.transport ? 5 : (activeType == CardType.liveWork ? 5 : 10);
            if (t.isNotEmpty && !currentTags.contains(t) && currentTags.length < maxTags) {
              setModalState(() {
                currentTags.add(t);
                tagInputController.clear();
              });
            }
          }

          final activeCategories = _categoriesByType[activeType] ??
              (activeType == CardType.liveWork ? _categories : const <CategoryModel>[]);
          final activeAccent = activeType.isLiveWork ? AppTheme.primary(context) : activeType.accentColor;

          return Padding(
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 20,
              bottom: MediaQuery.of(modalContext).viewInsets.bottom + 20,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Modal Header
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: activeType.isLiveWork && AppTheme.isDark(context)
                              ? const Color(0xFF134E4A)
                              : activeType.lightBgColor,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          isEditing ? Icons.edit_note_rounded : activeType.icon,
                          color: activeAccent,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isEditing
                                  ? context.tr('edit_card')
                                  : (activeType.isLiveWork
                                      ? context.tr('create_live_work')
                                      : context.trParams('create_type_card', {'type': activeType.trLabel(context)})),
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.textPrimary(context),
                              ),
                            ),
                            Text(
                              isEditing
                                  ? (cardToEdit.title)
                                  : context.tr('fill_details_desc'),
                              style: TextStyle(fontSize: 12, color: AppTheme.textSecondary(context)),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(sheetContext),
                        icon: Icon(Icons.close_rounded, color: AppTheme.textSecondary(context)),
                      ),
                    ],
                  ),
                  if (!isEditing && _allowedTypes.length > 1) ...[
                    const SizedBox(height: 12),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: _allowedTypes.map((typeOption) {
                          final selected = activeType == typeOption;
                          final pillColor = typeOption.isLiveWork ? AppTheme.primary(context) : typeOption.accentColor;
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: InkWell(
                              onTap: () => switchCreateType(typeOption),
                              borderRadius: BorderRadius.circular(20),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                                decoration: BoxDecoration(
                                  color: selected ? pillColor : AppTheme.subtleBackground(context),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: selected ? pillColor : AppTheme.border(context),
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      typeOption.icon,
                                      size: 14,
                                      color: selected ? Colors.white : pillColor,
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      typeOption.trLabel(context),
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.bold,
                                        color: selected ? Colors.white : AppTheme.textPrimary(context),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Divider(height: 1, color: AppTheme.divider(context)),
                  const SizedBox(height: 16),

                  // Title
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _buildFieldLabel(
                        activeType == CardType.business ? context.tr('business_name_upper') : context.tr('task_title'),
                        isRequired: true,
                      ),
                      Text(
                        '${titleController.text.length}/80',
                        style: const TextStyle(fontSize: 11, color: Color(0xFF94A3B8)),
                      ),
                    ],
                  ),
                  _buildModalInput(
                    controller: titleController,
                    hintText: activeType == CardType.business
                        ? context.tr('business_name_hint')
                        : context.tr('task_title_hint'),
                    onChanged: (_) => setModalState(() {}),
                  ),
                  const SizedBox(height: 14),

                  // Category Field
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildFieldLabel(context.tr('category').toUpperCase(), isRequired: true),
                      _buildCategorySelectorField(
                        selectedName: selectedCategoryId != null
                            ? (activeCategories
                                    .where((c) => c.id == selectedCategoryId)
                                    .map((c) => c.trName(context))
                                    .firstOrNull ??
                                (cardToEdit?.category?.id == selectedCategoryId ? cardToEdit?.category?.trName(context) : null))
                            : null,
                        placeholder: context.tr('choose_one'),
                        hasError: triedSubmit && selectedCategoryId == null,
                        onTap: () async {
                          FocusScope.of(modalContext).unfocus();
                          final pickedId = await Navigator.of(modalContext).push<int>(
                            MaterialPageRoute(
                              fullscreenDialog: true,
                              builder: (_) => _CategoryPickerFullScreen(
                                categories: activeCategories,
                                targetType: activeType.typeId,
                                selectedCategoryId: selectedCategoryId,
                                onCategoriesLoaded: (loaded) {
                                  if (mounted) {
                                    setState(() {
                                      _categoriesByType[activeType] = loaded;
                                      if (activeType == CardType.liveWork) {
                                        _categories = loaded;
                                      }
                                    });
                                  }
                                },
                              ),
                            ),
                          );
                          if (pickedId != null && modalContext.mounted) {
                            setModalState(() => selectedCategoryId = pickedId);
                          }
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  if (activeType == CardType.liveWork) ...[
                    // Expiry Time & Budget Type Row
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildFieldLabel(context.tr('expiry_time'), isRequired: true),
                              _buildModalDropdown<String>(
                                value: selectedExpiry,
                                hintText: context.tr('select_expiry'),
                                items: [
                                  DropdownMenuItem(value: '1 hour', child: Text(context.tr('expiry_1_hour'), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12))),
                                  DropdownMenuItem(value: '2 hours', child: Text(context.tr('expiry_2_hours'), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12))),
                                  DropdownMenuItem(value: '3 hours', child: Text(context.tr('expiry_3_hours'), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12))),
                                  DropdownMenuItem(value: '6 hours', child: Text(context.tr('expiry_6_hours'), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12))),
                                  DropdownMenuItem(value: '12 hours', child: Text(context.tr('expiry_12_hours'), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12))),
                                  DropdownMenuItem(value: '24 hours (Default)', child: Text(context.tr('expiry_24_hours_default'), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12))),
                                ],
                                onChanged: (val) {
                                  if (val != null) setModalState(() => selectedExpiry = val);
                                },
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildFieldLabel(context.tr('budget_type'), isRequired: true),
                              _buildModalDropdown<String>(
                                value: selectedBudgetType,
                                hintText: context.tr('choose_one'),
                                hasError: triedSubmit && selectedBudgetType == null,
                                items: [
                                  DropdownMenuItem(value: 'Negotiable', child: Text(context.tr('negotiable'), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12))),
                                  DropdownMenuItem(value: 'Fixed Price', child: Text(context.tr('fixed_price'), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12))),
                                  DropdownMenuItem(value: 'Per Hour', child: Text(context.tr('budget_per_hour'), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12))),
                                  DropdownMenuItem(value: 'Per Day', child: Text(context.tr('budget_per_day'), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12))),
                                ],
                                onChanged: (val) {
                                  if (val != null) setModalState(() => selectedBudgetType = val);
                                },
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (selectedBudgetType != null && selectedBudgetType != 'Negotiable') ...[
                      const SizedBox(height: 14),
                      _buildFieldLabel(context.tr('price_amount_inr'), isRequired: true),
                      _buildModalInput(
                        controller: priceController,
                        hintText: context.tr('price_hint_example'),
                        keyboardType: TextInputType.number,
                      ),
                    ],
                    const SizedBox(height: 14),
                  ] else ...[
                    CardTypeSpecificFormFields(
                      cardType: activeType,
                      draft: draft,
                      priceController: priceController,
                      servicePriceType: selectedBudgetType,
                      onServicePriceTypeChanged: (val) {
                        if (val != null) setModalState(() => selectedBudgetType = val);
                      },
                      refreshModal: setModalState,
                    ),
                  ],

                  // Describe the work / card
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _buildFieldLabel(
                        activeType.isLiveWork ? context.tr('describe_work') : context.tr('description_upper'),
                        isRequired: activeType.isLiveWork || activeType == CardType.transport,
                      ),
                      Text(
                        '${descController.text.length}/250',
                        style: const TextStyle(fontSize: 11, color: Color(0xFF94A3B8)),
                      ),
                    ],
                  ),
                  _buildModalInput(
                    controller: descController,
                    hintText: context.tr('describe_work_hint'),
                    maxLines: 4,
                    onChanged: (_) => setModalState(() {}),
                  ),
                  const SizedBox(height: 14),

                  // Tags / Skills / Features Input Section (hidden for Business storefront)
                  if (activeType != CardType.business) ...[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _buildFieldLabel(
                          activeType == CardType.service
                              ? context.tr('tools_used_upper')
                              : (activeType == CardType.transport
                                  ? context.tr('vehicle_features_upper')
                                  : (activeType == CardType.job
                                      ? context.tr('skills_required_upper')
                                      : (activeType == CardType.freelancer ? context.tr('skills_upper') : context.tr('tags')))),
                        ),
                        Text(
                          context.trParams('tags_count', {'count': '${currentTags.length}'}),
                          style: const TextStyle(fontSize: 11, color: Color(0xFF94A3B8)),
                        ),
                      ],
                    ),
                    if (currentTags.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: currentTags.map((tag) {
                            return Chip(
                              label: Text(
                                tag,
                                style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: activeAccent),
                              ),
                              backgroundColor: activeType.lightBgColor,
                              deleteIcon: const Icon(Icons.close, size: 14, color: Colors.grey),
                              onDeleted: () {
                                setModalState(() {
                                  currentTags.remove(tag);
                                });
                              },
                            );
                          }).toList(),
                        ),
                      ),
                    TextField(
                      controller: tagInputController,
                      style: TextStyle(fontSize: 13, color: AppTheme.textPrimary(context)),
                      onSubmitted: (_) => addTagFromInput(),
                      decoration: InputDecoration(
                        hintText: context.tr('tags_hint'),
                        hintStyle: TextStyle(color: AppTheme.textSecondary(context), fontSize: 12),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        filled: true,
                        fillColor: AppTheme.inputFill(context),
                        suffixIcon: IconButton(
                          icon: Icon(Icons.add_circle_outline_rounded, color: activeAccent),
                          onPressed: addTagFromInput,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: AppTheme.border(context)),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: activeAccent, width: 1.5),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],

                  if (activeType == CardType.liveWork) ...[
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildFieldLabel(context.tr('work_type_optional_upper')),
                              _buildModalInput(
                                controller: draft.workTypeCtrl,
                                hintText: context.tr('work_type_hint'),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildFieldLabel(context.tr('exp_years_upper')),
                              _buildModalInput(
                                controller: draft.experienceYearsCtrl,
                                hintText: context.tr('exp_years_hint'),
                                keyboardType: TextInputType.number,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                  ],

                  // Photos Section Header
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _buildFieldLabel(context.tr('photos')),
                      Text(
                        context.trParams('images_count', {'count': '${modalPhotos.length}'}),
                        style: const TextStyle(fontSize: 11, color: Color(0xFF94A3B8)),
                      ),
                    ],
                  ),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        ...modalPhotos.asMap().entries.map((entry) {
                          final idx = entry.key;
                          final item = entry.value;

                          return Container(
                            margin: const EdgeInsets.only(right: 10),
                            width: 85,
                            height: 85,
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(12),
                                  child: item.isLocal
                                      ? Image.file(item.localFile!, fit: BoxFit.cover)
                                      : Image.network(
                                          item.networkUrl!,
                                          fit: BoxFit.cover,
                                          errorBuilder: (context, error, stackTrace) => Container(
                                            color: const Color(0xFFE2E8F0),
                                            child: const Icon(Icons.broken_image_rounded, color: Colors.grey, size: 24),
                                          ),
                                        ),
                                ),
                                // Main Badge / Set Main Button at Bottom
                                Positioned(
                                  bottom: 4,
                                  left: 4,
                                  right: 4,
                                  child: GestureDetector(
                                    onTap: () {
                                      if (!item.isMain) {
                                        setModalState(() {
                                          for (int i = 0; i < modalPhotos.length; i++) {
                                            modalPhotos[i].isMain = (i == idx);
                                          }
                                        });
                                      }
                                    },
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(vertical: 3),
                                      decoration: BoxDecoration(
                                        color: item.isMain
                                            ? const Color(0xFF094943)
                                            : Colors.black.withValues(alpha: 0.65),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        item.isMain ? context.tr('main_badge') : context.tr('set_main'),
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 9,
                                          fontWeight: item.isMain ? FontWeight.bold : FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                // Remove Image Button (Red × Top Right)
                                Positioned(
                                  top: 4,
                                  right: 4,
                                  child: GestureDetector(
                                    onTap: () {
                                      setModalState(() {
                                        final removed = modalPhotos.removeAt(idx);
                                        if (removed.mediaId != null) {
                                          removeImageIds.add(removed.mediaId!);
                                        }
                                        if (removed.isMain && modalPhotos.isNotEmpty) {
                                          modalPhotos[0].isMain = true;
                                        }
                                      });
                                    },
                                    child: Container(
                                      padding: const EdgeInsets.all(3),
                                      decoration: const BoxDecoration(
                                        color: Colors.redAccent,
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(Icons.close, color: Colors.white, size: 12),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                        if (modalPhotos.length < 3)
                          GestureDetector(
                            onTap: pickPhoto,
                            child: Container(
                              width: 85,
                              height: 85,
                              decoration: BoxDecoration(
                                color: AppTheme.subtleBackground(context),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: AppTheme.border(context)),
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.add_a_photo_outlined,
                                    color: AppTheme.isDark(context) ? const Color(0xFF2DD4BF) : AppTheme.primary(context),
                                    size: 22,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    context.tr('add_photo'),
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                      color: AppTheme.isDark(context) ? const Color(0xFF2DD4BF) : AppTheme.primary(context),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'ⓘ ${context.tr('photo_instructions')}',
                    style: TextStyle(fontSize: 11, color: AppTheme.textSecondary(context)),
                  ),
                  const SizedBox(height: 20),

                  // Modal Actions
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      ElevatedButton(
                        onPressed: isSubmitting ? null : () => Navigator.pop(modalContext),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.subtleBackground(context),
                          foregroundColor: AppTheme.textPrimary(context),
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        child: Text(context.tr('cancel'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                      ),
                      const SizedBox(width: 12),
                      ElevatedButton(
                        onPressed: isSubmitting
                            ? null
                            : () async {
                                final title = titleController.text.trim();
                                if (title.isEmpty) {
                                  AppDialogs.showToastModal(
                                    context,
                                    message: context.tr('enter_task_title'),
                                    icon: Icons.warning_amber_rounded,
                                    iconColor: Colors.orange,
                                    iconBgColor: const Color(0xFFFEF3C7),
                                  );
                                  return;
                                }
                                if (selectedCategoryId == null) {
                                  setModalState(() {
                                    triedSubmit = true;
                                  });
                                  AppDialogs.showToastModal(
                                    context,
                                    message: context.tr('please_select_category'),
                                    icon: Icons.warning_amber_rounded,
                                    iconColor: Colors.orange,
                                    iconBgColor: const Color(0xFFFEF3C7),
                                  );
                                  return;
                                }
                                if (activeType == CardType.liveWork && selectedBudgetType == null) {
                                  setModalState(() {
                                    triedSubmit = true;
                                  });
                                  AppDialogs.showToastModal(
                                    context,
                                    message: context.tr('please_select_budget_type'),
                                    icon: Icons.warning_amber_rounded,
                                    iconColor: Colors.orange,
                                    iconBgColor: const Color(0xFFFEF3C7),
                                  );
                                  return;
                                }

                                final desc = descController.text.trim();
                                final priceVal = double.tryParse(priceController.text.trim());

                                if (activeType == CardType.transport) {
                                  if (desc.isEmpty) {
                                    AppDialogs.showToastModal(
                                      context,
                                      message: context.tr('val_enter_vehicle_desc'),
                                      icon: Icons.warning_amber_rounded,
                                      iconColor: Colors.orange,
                                      iconBgColor: const Color(0xFFFEF3C7),
                                    );
                                    return;
                                  }
                                  if (draft.vehicleMakeCtrl.text.trim().isEmpty ||
                                      draft.vehicleModelCtrl.text.trim().isEmpty) {
                                    AppDialogs.showToastModal(
                                      context,
                                      message: context.tr('val_enter_vehicle_make_model'),
                                      icon: Icons.warning_amber_rounded,
                                      iconColor: Colors.orange,
                                      iconBgColor: const Color(0xFFFEF3C7),
                                    );
                                    return;
                                  }
                                  if (draft.transportType == 'passenger') {
                                    final cap = int.tryParse(draft.passengerCapacityCtrl.text.trim());
                                    if (cap == null || cap < 1 || cap > 120) {
                                      AppDialogs.showToastModal(
                                        context,
                                        message: context.tr('val_passenger_capacity_range'),
                                        icon: Icons.warning_amber_rounded,
                                        iconColor: Colors.orange,
                                        iconBgColor: const Color(0xFFFEF3C7),
                                      );
                                      return;
                                    }
                                  } else if (draft.cargoSizeCtrl.text.trim().isEmpty) {
                                    AppDialogs.showToastModal(
                                      context,
                                      message: context.tr('val_enter_cargo_capacity'),
                                      icon: Icons.warning_amber_rounded,
                                      iconColor: Colors.orange,
                                      iconBgColor: const Color(0xFFFEF3C7),
                                    );
                                    return;
                                  }
                                  if (!draft.useLiveLocation && draft.locationCtrl.text.trim().isEmpty) {
                                    AppDialogs.showToastModal(
                                      context,
                                      message: context.tr('val_enter_location_or_gps'),
                                      icon: Icons.warning_amber_rounded,
                                      iconColor: Colors.orange,
                                      iconBgColor: const Color(0xFFFEF3C7),
                                    );
                                    return;
                                  }
                                  if (draft.transportPriceType != 'negotiable' &&
                                      (priceVal == null || priceVal < 1)) {
                                    AppDialogs.showToastModal(
                                      context,
                                      message: context.tr('val_enter_valid_price'),
                                      icon: Icons.warning_amber_rounded,
                                      iconColor: Colors.orange,
                                      iconBgColor: const Color(0xFFFEF3C7),
                                    );
                                    return;
                                  }
                                }

                                setModalState(() {
                                  isSubmitting = true;
                                });

                                final List<File> filesToSend = [];
                                int? mainImageIdx;
                                int? mainImageId;

                                for (final p in modalPhotos) {
                                  if (p.isLocal) {
                                    filesToSend.add(p.localFile!);
                                    if (p.isMain) {
                                      mainImageIdx = filesToSend.length - 1;
                                    }
                                  } else if (p.isNetwork && p.isMain && p.mediaId != null) {
                                    mainImageId = p.mediaId;
                                  }
                                }

                                if (mainImageId == null && mainImageIdx == null && filesToSend.isNotEmpty) {
                                  mainImageIdx = 0;
                                }

                                ApiResponse response;

                                if (activeType == CardType.liveWork) {
                                  final apiPriceType = _formatBudgetTypeForApi(selectedBudgetType!);
                                  final apiPriceUnit = _formatBudgetUnitForApi(selectedBudgetType!);
                                  final trimmedWorkType = draft.workTypeCtrl.text.trim();
                                  final parsedExp = int.tryParse(draft.experienceYearsCtrl.text.trim());
                                  if (isEditing) {
                                    response = await MyLiveWorkService.updateLiveWorkCard(
                                      id: cardToEdit.id,
                                      title: title,
                                      categoryId: selectedCategoryId,
                                      description: desc,
                                      price: priceVal,
                                      priceType: apiPriceType,
                                      priceUnit: apiPriceUnit,
                                      location: cardToEdit.location ?? PresenceService.currentPlaceName,
                                      expiryTime: selectedExpiry,
                                      tags: currentTags,
                                      images: filesToSend.isNotEmpty ? filesToSend : null,
                                      mainImageIdx: mainImageIdx,
                                      mainImageId: mainImageId,
                                      removeImageIds: removeImageIds.isNotEmpty ? removeImageIds : null,
                                      workType: trimmedWorkType.isNotEmpty ? trimmedWorkType : null,
                                      experienceYears: parsedExp,
                                    );
                                  } else {
                                    response = await MyLiveWorkService.createLiveWorkCard(
                                      title: title,
                                      categoryId: selectedCategoryId,
                                      description: desc,
                                      price: priceVal,
                                      priceType: apiPriceType,
                                      priceUnit: apiPriceUnit,
                                      location: PresenceService.currentPlaceName,
                                      expiryTime: selectedExpiry,
                                      tags: currentTags,
                                      images: filesToSend.isNotEmpty ? filesToSend : null,
                                      mainImageIdx: mainImageIdx,
                                      workType: trimmedWorkType.isNotEmpty ? trimmedWorkType : null,
                                      experienceYears: parsedExp,
                                    );
                                  }
                                } else {
                                  final loc = draft.locationCtrl.text.trim();
                                  final Map<String, dynamic> payload = {
                                    'category_id': selectedCategoryId,
                                    'description': desc,
                                    if (loc.isNotEmpty) 'location': loc,
                                    if (draft.latitude != null) 'latitude': draft.latitude,
                                    if (draft.longitude != null) 'longitude': draft.longitude,
                                  };

                                  if (activeType == CardType.service) {
                                    final svcPriceType = _formatBudgetTypeForApi(selectedBudgetType ?? 'Negotiable');
                                    payload.addAll({
                                      'title': title,
                                      'available_from_day': draft.availableFromDay,
                                      'available_to_day': draft.availableToDay,
                                      'available_from_time': draft.availableFromTimeCtrl.text.trim(),
                                      'available_to_time': draft.availableToTimeCtrl.text.trim(),
                                      'price_type': svcPriceType,
                                      'price_unit': draft.servicePriceUnit,
                                      if (svcPriceType != 'negotiable' && priceVal != null) 'price': priceVal,
                                      'expiry_days': draft.expiryDays,
                                      if (currentTags.isNotEmpty) 'tools_used': currentTags,
                                    });
                                  } else if (activeType == CardType.transport) {
                                    payload.addAll({
                                      'title': title,
                                      'transport_type': draft.transportType,
                                      'vehicle_make': draft.vehicleMakeCtrl.text.trim(),
                                      'vehicle_model': draft.vehicleModelCtrl.text.trim(),
                                      if (draft.transportType == 'passenger')
                                        'passenger_capacity': int.tryParse(draft.passengerCapacityCtrl.text.trim()) ?? 4
                                      else
                                        'cargo_size': draft.cargoSizeCtrl.text.trim(),
                                      'use_live_location': draft.useLiveLocation,
                                      'price_type': draft.transportPriceType,
                                      if (draft.transportPriceType != 'negotiable' && priceVal != null) 'price': priceVal,
                                      'expiry_days': draft.expiryDays,
                                      if (currentTags.isNotEmpty) 'features': currentTags,
                                    });
                                  } else if (activeType == CardType.job) {
                                    final minVal = double.tryParse(draft.salaryMinCtrl.text.trim());
                                    final maxVal = double.tryParse(draft.salaryMaxCtrl.text.trim());
                                    payload.addAll({
                                      'title': title,
                                      'job_type': draft.jobType,
                                      'salary_type': draft.salaryType,
                                      if (draft.salaryType != 'negotiable' && minVal != null) 'salary_min': minVal,
                                      if (draft.salaryType == 'range' && maxVal != null) 'salary_max': maxVal,
                                      if (int.tryParse(draft.vacanciesCtrl.text.trim()) != null)
                                        'vacancies': int.parse(draft.vacanciesCtrl.text.trim()),
                                      if (draft.experienceReqCtrl.text.trim().isNotEmpty)
                                        'experience_required': draft.experienceReqCtrl.text.trim(),
                                      if (draft.educationReqCtrl.text.trim().isNotEmpty)
                                        'education_required': draft.educationReqCtrl.text.trim(),
                                      'is_remote': draft.isRemote,
                                      'expiry_days': draft.expiryDays,
                                      if (currentTags.isNotEmpty) 'skills_required': currentTags,
                                    });
                                  } else if (activeType == CardType.freelancer) {
                                    final minVal = double.tryParse(draft.rateMinCtrl.text.trim());
                                    final maxVal = double.tryParse(draft.rateMaxCtrl.text.trim());
                                    final portfolioUrl = _normalizeHttpUrl(draft.portfolioUrlCtrl.text);
                                    payload.addAll({
                                      'title': title,
                                      'expertise_level': draft.expertiseLevel,
                                      'rate_type': draft.rateType,
                                      if (draft.rateType != 'negotiable' && minVal != null) 'rate_min': minVal,
                                      if (draft.rateType != 'negotiable' && maxVal != null) 'rate_max': maxVal,
                                      if (draft.availabilityCtrl.text.trim().isNotEmpty)
                                        'availability': draft.availabilityCtrl.text.trim(),
                                      'portfolio_url': ?portfolioUrl,
                                      'is_remote': draft.isRemote,
                                      'expiry_days': draft.expiryDays,
                                      if (currentTags.isNotEmpty) 'skills': currentTags,
                                    });
                                  } else if (activeType == CardType.business) {
                                    final socials = <String, String>{};
                                    final ig = _normalizeHttpUrl(draft.instagramCtrl.text);
                                    final fb = _normalizeHttpUrl(draft.facebookCtrl.text);
                                    final li = _normalizeHttpUrl(draft.linkedinCtrl.text);
                                    if (ig != null) socials['instagram'] = ig;
                                    if (fb != null) socials['facebook'] = fb;
                                    if (li != null) socials['linkedin'] = li;
                                    payload.addAll({
                                      'business_name': title,
                                      if (draft.businessTypeCtrl.text.trim().isNotEmpty)
                                        'business_type': draft.businessTypeCtrl.text.trim(),
                                      if (draft.industryCtrl.text.trim().isNotEmpty)
                                        'industry': draft.industryCtrl.text.trim(),
                                      if (draft.workingDaysCtrl.text.trim().isNotEmpty)
                                        'working_days': draft.workingDaysCtrl.text.trim(),
                                      if (draft.workingHoursCtrl.text.trim().isNotEmpty)
                                        'working_hours_text': draft.workingHoursCtrl.text.trim(),
                                      if (draft.emailCtrl.text.trim().isNotEmpty)
                                        'email': draft.emailCtrl.text.trim(),
                                      if (socials.isNotEmpty) 'social_links': socials,
                                    });
                                  }

                                  if (isEditing) {
                                    response = await MyLiveWorkService.updateCard(
                                      cardType: activeType,
                                      id: cardToEdit.id,
                                      payload: payload,
                                      images: filesToSend.isNotEmpty ? filesToSend : null,
                                      mainImageIdx: mainImageIdx,
                                      mainImageId: mainImageId,
                                      removeImageIds: removeImageIds.isNotEmpty ? removeImageIds : null,
                                    );
                                  } else {
                                    response = await MyLiveWorkService.createCard(
                                      cardType: activeType,
                                      payload: payload,
                                      images: filesToSend.isNotEmpty ? filesToSend : null,
                                      mainImageIdx: mainImageIdx,
                                    );
                                  }
                                }

                                if (response.success) {
                                  if (sheetContext.mounted) {
                                    Navigator.pop(sheetContext);
                                  }
                                  if (mounted) {
                                    final coinsAwarded = (response.meta?['coins_awarded'] is num)
                                        ? (response.meta!['coins_awarded'] as num).toInt()
                                        : 0;
                                    final baseMsg = isEditing
                                        ? context.tr('card_updated_toast')
                                        : context.tr('card_published_toast');
                                    final rewardBadge = coinsAwarded == 1
                                        ? context.trParams('card_coin_reward_singular', {'count': '$coinsAwarded'})
                                        : context.trParams('card_coin_reward_plural', {'count': '$coinsAwarded'});
                                    AppDialogs.showToastModal(
                                      context,
                                      message: coinsAwarded > 0
                                          ? '$baseMsg $rewardBadge'
                                          : baseMsg,
                                    );
                                  }
                                  _loadData();
                                } else if (response.isSubscriptionError) {
                                  if (sheetContext.mounted) {
                                    Navigator.pop(sheetContext);
                                  }
                                  if (mounted) {
                                    _handleSubscriptionResponseError(response);
                                  }
                                } else {
                                  if (sheetContext.mounted) {
                                    setModalState(() {
                                      isSubmitting = false;
                                    });
                                  }
                                  if (mounted) {
                                    AppDialogs.showToastModal(
                                      context,
                                      message: response.message.isNotEmpty
                                          ? response.message
                                          : (isEditing ? context.tr('update_failed') : context.tr('creation_failed')),
                                      icon: Icons.error_outline_rounded,
                                      iconColor: Colors.redAccent,
                                      iconBgColor: const Color(0xFFFEE2E2),
                                    );
                                  }
                                }
                              },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: activeAccent,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        child: isSubmitting
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                              )
                            : Row(
                                children: [
                                  Icon(isEditing ? Icons.check_rounded : Icons.publish_rounded, color: Colors.white, size: 16),
                                  const SizedBox(width: 6),
                                  Text(
                                    isEditing ? context.tr('save_changes') : context.tr('publish_card'),
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                  ),
                                ],
                              ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildFieldLabel(String label, {bool isRequired = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: RichText(
        text: TextSpan(
          children: [
            TextSpan(
              text: label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: AppTheme.textPrimary(context),
                letterSpacing: 0.5,
              ),
            ),
            if (isRequired)
              const TextSpan(
                text: ' *',
                style: TextStyle(
                  color: Colors.redAccent,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildModalInput({
    required TextEditingController controller,
    required String hintText,
    int maxLines = 1,
    TextInputType? keyboardType,
    void Function(String)? onChanged,
  }) {
    return TextField(
      controller: controller,
      maxLines: maxLines,
      keyboardType: keyboardType,
      onChanged: onChanged,
      style: TextStyle(fontSize: 13, color: AppTheme.textPrimary(context)),
      decoration: InputDecoration(
        hintText: hintText,
        hintStyle: TextStyle(color: AppTheme.textSecondary(context), fontSize: 12),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        filled: true,
        fillColor: AppTheme.inputFill(context),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: AppTheme.border(context)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: AppTheme.primary(context), width: 1.5),
        ),
      ),
    );
  }

  Widget _buildCategorySelectorField({
    required String? selectedName,
    required String placeholder,
    required bool hasError,
    required VoidCallback onTap,
  }) {
    final bool hasValue = selectedName != null && selectedName.isNotEmpty;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: AppTheme.inputFill(context),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: hasError ? Colors.redAccent : AppTheme.border(context),
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                hasValue ? selectedName : placeholder,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: hasValue ? 13 : 12,
                  color: hasValue ? AppTheme.textPrimary(context) : AppTheme.textSecondary(context),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              Icons.keyboard_arrow_down_rounded,
              color: AppTheme.textSecondary(context),
              size: 20,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildModalDropdown<T>({
    required T? value,
    required String hintText,
    required List<DropdownMenuItem<T>> items,
    required void Function(T?) onChanged,
    bool hasError = false,
  }) {
    return DropdownButtonFormField<T>(
      initialValue: value,
      hint: Text(
        hintText,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: AppTheme.textSecondary(context), fontSize: 12),
      ),
      items: items,
      onChanged: onChanged,
      isExpanded: true,
      dropdownColor: AppTheme.surface(context),
      style: TextStyle(fontSize: 12, color: AppTheme.textPrimary(context)),
      icon: Icon(Icons.keyboard_arrow_down_rounded, color: AppTheme.textSecondary(context), size: 20),
      decoration: InputDecoration(
        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        filled: true,
        fillColor: AppTheme.inputFill(context),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: hasError ? Colors.redAccent : AppTheme.border(context)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(
            color: hasError ? Colors.redAccent : const Color(0xFF094943),
            width: 1.5,
          ),
        ),
      ),
    );
  }

  Widget _buildGuestPromptScreen() {
    final primaryDark = AppTheme.primary(context);

    return Scaffold(
      backgroundColor: AppTheme.background(context),
      appBar: AppBar(
        backgroundColor: AppTheme.appBarBg(context),
        elevation: 0,
        title: Text(context.tr('my_cards'), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
      ),
      body: RefreshIndicator(
        onRefresh: _loadData,
        color: primaryDark,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Container(
            constraints: BoxConstraints(
              minHeight: MediaQuery.of(context).size.height - kToolbarHeight - MediaQuery.of(context).padding.top,
            ),
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(22),
                      decoration: BoxDecoration(
                        color: AppTheme.isDark(context) ? const Color(0xFF134E4A) : const Color(0xFFE6F4F1),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(Icons.lock_outline_rounded, size: 54, color: primaryDark),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      context.tr('sign_in_required'),
                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: AppTheme.textPrimary(context)),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      context.tr('sign_in_manage_cards'),
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13, color: AppTheme.textSecondary(context), height: 1.4),
                    ),
                    const SizedBox(height: 28),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton.icon(
                        onPressed: () async {
                          final result = await Navigator.push(
                            context,
                            MaterialPageRoute(builder: (context) => const LoginScreen()),
                          );
                          if (result == true) {
                            _loadData();
                          }
                        },
                        icon: const Icon(Icons.login_rounded, color: Colors.white),
                        label: Text(context.tr('sign_in_register'), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.white)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: primaryDark,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!AuthService.isLoggedIn()) {
      return _buildGuestPromptScreen();
    }

    final primaryDark = AppTheme.primary(context);
    final isDark = AppTheme.isDark(context);
    final activeCount = _typeFilteredCards.where((c) => c.isActive && !c.isExpired).length;

    return Scaffold(
      backgroundColor: AppTheme.background(context),
      body: Stack(
        children: [
          Container(
            height: 180,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: isDark
                    ? [
                        const Color(0xFF042F2E),
                        const Color(0xFF0F172A),
                        const Color(0xFF0F172A),
                      ]
                    : [
                        const Color(0xFF064E3B),
                        const Color(0xFF094943),
                        const Color(0xFF0D9488),
                      ],
              ),
            ),
          ),

          SafeArea(
            child: Column(
              children: [
                // Custom App Bar Header
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Row(
                    children: [
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              context.tr('my_cards'),
                              style: const TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                            Text(
                              context.tr('create_edit_cards_desc'),
                              style: const TextStyle(
                                fontSize: 12,
                                color: Colors.white70,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(
                          Icons.refresh_rounded,
                          color: Colors.white,
                        ),
                        onPressed: _loadData,
                      ),
                    ],
                  ),
                ),

                // Body Content
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: _loadData,
                    color: primaryDark,
                    child: SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Banner
                          _buildHeroBannerCard(activeCount),
                          const SizedBox(height: 16),

                          // Role-gated Card Type Switcher Bar (when multiple card types exist)
                          if (_visibleTypeTabs.length > 1) ...[
                            _buildCardTypeSwitcherBar(),
                            const SizedBox(height: 14),
                          ],

                          // Status Filter Chips
                          _buildStatusFilterRow(),
                          const SizedBox(height: 18),

                          // Cards List
                          if (_isLoading)
                            Padding(
                              padding: const EdgeInsets.all(40),
                              child: Center(
                                child: CircularProgressIndicator(color: primaryDark),
                              ),
                            )
                          else if (_filteredCards.isEmpty)
                            Container(
                              padding: const EdgeInsets.all(30),
                              width: double.infinity,
                              decoration: BoxDecoration(
                                color: AppTheme.surface(context),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(color: AppTheme.border(context)),
                              ),
                              child: Column(
                                children: [
                                  Icon(
                                    _selectedTypeTab?.icon ?? Icons.inventory_2_outlined,
                                    size: 48,
                                    color: AppTheme.textSecondary(context),
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    _selectedTypeTab == null || _selectedTypeTab!.isLiveWork
                                        ? context.tr('no_live_work_cards_found')
                                        : context.trParams('no_type_cards_found', {
                                            'type': _selectedTypeTab!.trLabel(context),
                                          }),
                                    style: TextStyle(color: AppTheme.textSecondary(context), fontWeight: FontWeight.bold),
                                  ),
                                ],
                              ),
                            )
                          else
                            ListView.builder(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: _filteredCards.length,
                              itemBuilder: (context, index) {
                                final card = _filteredCards[index];
                                return _buildWebStyleWorkCard(card);
                              },
                            ),
                          const SizedBox(height: 16),

                          Center(
                            child: Text(
                              context.trParams('showing_cards_count', {
                                'shown': '${_filteredCards.length}',
                                'total': '${_typeFilteredCards.length}',
                              }),
                              style: const TextStyle(
                                fontSize: 13,
                                color: Color(0xFF64748B),
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCardTypeSwitcherBar() {
    final primaryDark = AppTheme.primary(context);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _buildTypeTabChip(
            type: null,
            label: '${context.tr('all')} ${_countByType(null)}',
            icon: Icons.grid_view_rounded,
            accent: primaryDark,
          ),
          ..._visibleTypeTabs.map((t) {
            final accent = t.isLiveWork ? primaryDark : t.accentColor;
            return _buildTypeTabChip(
              type: t,
              label: '${t.trLabel(context)} ${_countByType(t)}',
              icon: t.icon,
              accent: accent,
            );
          }),
        ],
      ),
    );
  }

  Widget _buildTypeTabChip({
    required CardType? type,
    required String label,
    required IconData icon,
    required Color accent,
  }) {
    final bool selected = _selectedTypeTab == type;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: InkWell(
        onTap: () => setState(() => _selectedTypeTab = type),
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
          decoration: BoxDecoration(
            color: selected ? accent : AppTheme.surface(context),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: selected ? accent : AppTheme.border(context),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 15, color: selected ? Colors.white : accent),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.bold : FontWeight.w600,
                  color: selected ? Colors.white : AppTheme.textPrimary(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeroBannerCard(int activeCount) {
    final primaryDark = AppTheme.primary(context);
    final selectedType = _selectedTypeTab;
    final Color ctaColor = selectedType == null || selectedType.isLiveWork
        ? primaryDark
        : selectedType.accentColor;
    final String ctaLabel = selectedType == null || selectedType.isLiveWork
        ? context.tr('create_card')
        : context.trParams('create_type', {'type': selectedType.trLabel(context)});

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surface(context),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppTheme.border(context)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: AppTheme.isDark(context) ? 0.2 : 0.05),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: ctaColor,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(
                  selectedType?.icon ?? Icons.business_center_rounded,
                  color: Colors.white,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      selectedType == null
                          ? context.tr('my_cards')
                          : context.trParams('type_cards', {'type': selectedType.trLabel(context)}),
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textPrimary(context),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      context.tr('create_edit_cards_desc'),
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF64748B),
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (_subscriptionOverview != null) ...[
            _buildSubscriptionQuotaStrip(),
            const SizedBox(height: 12),
          ],
          Row(
            children: [
              _buildStatPill('${_typeFilteredCards.length}', context.tr('total')),
              const SizedBox(width: 8),
              _buildStatPill('$activeCount', context.tr('active')),
              const SizedBox(width: 10),
              Expanded(
                child: SizedBox(
                  height: 42,
                  child: ElevatedButton(
                    onPressed: () => _showCardModal(
                      initialCardType: selectedType ?? CardType.liveWork,
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: ctaColor,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.add_rounded, color: Colors.white, size: 18),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            ctaLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSubscriptionQuotaStrip() {
    final overview = _subscriptionOverview!;
    final active = overview.activeSubscription;
    final targetType = _selectedTypeTab ?? CardType.liveWork;
    final usage = overview.usageMap[targetType.snakeSlug];
    final primaryDark = AppTheme.primary(context);
    final hasSub = active != null;
    final atCap = usage == null ? !hasSub : usage.isAtLimit;

    return InkWell(
      onTap: () async {
        await Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const SubscriptionsScreen()),
        );
        if (mounted) _loadData();
      },
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: !hasSub
              ? const Color(0xFFFEE2E2)
              : (atCap ? const Color(0xFFFEF3C7) : primaryDark.withValues(alpha: 0.08)),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: !hasSub
                ? const Color(0xFFFCA5A5)
                : (atCap ? const Color(0xFFFDE68A) : primaryDark.withValues(alpha: 0.25)),
          ),
        ),
        child: Row(
          children: [
            Icon(
              Icons.workspace_premium_rounded,
              size: 16,
              color: !hasSub
                  ? const Color(0xFFDC2626)
                  : (atCap ? const Color(0xFFD97706) : primaryDark),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                !hasSub
                    ? context.tr('no_active_plan_banner')
                    : (usage == null
                        ? active.trTitle
                        : '${active.trTitle} • ${usage.trLabel}: ${usage.used}/${usage.isUnlimited ? '∞' : usage.limit}'),
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.bold,
                  color: !hasSub
                      ? const Color(0xFF991B1B)
                      : (atCap ? const Color(0xFF92400E) : AppTheme.textPrimary(context)),
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Text(
              !hasSub
                  ? context.tr('subscribe_arrow')
                  : (atCap ? context.tr('upgrade_arrow') : context.tr('plans')),
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.bold,
                color: !hasSub ? const Color(0xFFDC2626) : primaryDark,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatPill(String count, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        children: [
          Text(
            count,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Color(0xFF0F172A),
            ),
          ),
          Text(
            label,
            style: const TextStyle(
              fontSize: 10,
              color: Color(0xFF64748B),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusFilterRow() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _buildStatusChip(0, context.tr('all')),
          const SizedBox(width: 8),
          _buildStatusChip(1, context.tr('active')),
          const SizedBox(width: 8),
          _buildStatusChip(2, context.tr('paused')),
          const SizedBox(width: 8),
          _buildStatusChip(3, context.tr('expired')),
        ],
      ),
    );
  }

  Widget _buildStatusChip(int index, String label) {
    final bool isSelected = _selectedStatusTab == index;
    final count = _countByTab(index);
    final primaryDark = AppTheme.primary(context);

    return InkWell(
      onTap: () {
        setState(() {
          _selectedStatusTab = index;
        });
      },
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? primaryDark : AppTheme.surface(context),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? primaryDark : AppTheme.border(context),
          ),
        ),
        child: Text(
          '$label $count',
          style: TextStyle(
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
            color: isSelected ? Colors.white : AppTheme.textPrimary(context),
          ),
        ),
      ),
    );
  }

  Widget _buildWebStyleWorkCard(LiveWorkCardModel card) {
    final primaryDark = AppTheme.primary(context);
    final isDark = AppTheme.isDark(context);
    final manageType = _resolveManageType(card);
    final Color accent = manageType.isLiveWork ? primaryDark : manageType.accentColor;
    final coverImage = card.thumbnailUrl ?? (card.images.isNotEmpty ? card.images.first : null);
    final cardTags = card.displayTags;

    String? typeHighlight;
    if (manageType == CardType.transport) {
      final parts = [card.displayVehicleLabel, card.getTrDisplayCapacity(context)]
          .where((e) => e.trim().isNotEmpty)
          .toList();
      if (parts.isNotEmpty) typeHighlight = parts.join(' · ');
    } else if (manageType == CardType.job) {
      typeHighlight = '${card.getTrJobTypeDisplay(context)}${card.isRemote ? ' · ${context.tr('remote')}' : ''}';
    } else if (manageType == CardType.freelancer) {
      typeHighlight = '${card.getTrExpertiseLevelDisplay(context)}${card.isRemote ? ' · ${context.tr('remote')}' : ''}';
    } else if (manageType == CardType.business) {
      typeHighlight = context.trParams('menu_items_offers_summary', {
        'items': '${card.itemsCount}',
        'posts': '${card.postsCount}',
      });
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: AppTheme.surface(context),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.border(context)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.03),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Banner / Cover Photo with Badges (tap to preview CardDetailScreen)
          GestureDetector(
            onTap: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => CardDetailScreen(
                    card: card,
                    cardType: manageType.apiSlug,
                  ),
                ),
              );
              if (mounted) _loadData();
            },
            child: Stack(
              children: [
                ClipRRect(
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                  child: coverImage != null && coverImage.isNotEmpty
                      ? Image.network(
                          coverImage,
                          width: double.infinity,
                          height: 160,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) => Container(
                            height: 160,
                            width: double.infinity,
                            color: manageType.lightBgColor,
                            child: Icon(manageType.icon, color: accent, size: 42),
                          ),
                        )
                      : Container(
                          height: 160,
                          width: double.infinity,
                          color: isDark ? const Color(0xFF1E293B) : manageType.lightBgColor,
                          child: Icon(manageType.icon, color: accent, size: 42),
                        ),
                ),

                // Status & Card Type Badges Top Left
                Positioned(
                  top: 12,
                  left: 12,
                  right: 110,
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: card.isExpired
                              ? const Color(0xFFFEE2E2)
                              : (card.isPaused ? const Color(0xFFFEF3C7) : const Color(0xFFDCFCE7)),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.brightness_1_rounded,
                              size: 8,
                              color: card.isExpired
                                  ? const Color(0xFFDC2626)
                                  : (card.isPaused ? const Color(0xFFD97706) : const Color(0xFF166534)),
                            ),
                            const SizedBox(width: 5),
                            Text(
                              card.getTrStatusLabel(context),
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: card.isExpired
                                    ? const Color(0xFFDC2626)
                                    : (card.isPaused ? const Color(0xFFD97706) : const Color(0xFF166534)),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                        decoration: BoxDecoration(
                          color: accent,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(manageType.icon, size: 11, color: Colors.white),
                            const SizedBox(width: 4),
                            Text(
                              manageType.trLabel(context),
                              style: const TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                // Price Badge Top Right
                Positioned(
                  top: 12,
                  right: 12,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(color: Colors.black.withValues(alpha: 0.1), blurRadius: 4),
                      ],
                    ),
                    child: Text(
                      manageType == CardType.business
                          ? (card.businessType?.isNotEmpty == true ? card.businessType! : manageType.trLabel(context))
                          : card.getTrFormattedPrice(context),
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: accent,
                      ),
                    ),
                  ),
                ),

                // Expiry Time Pill Bottom Left
                Positioned(
                  bottom: 12,
                  left: 12,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.75),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.access_time_rounded, color: Colors.white, size: 12),
                        const SizedBox(width: 4),
                        Text(
                          card.getTrFormattedExpiresIn(context),
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Category Badge Bottom Right
                if (card.category != null)
                  Positioned(
                    bottom: 12,
                    right: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.75),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        card.category!.name,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),

          // Content Details Body
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  card.title,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textPrimary(context),
                  ),
                ),
                if (typeHighlight != null && typeHighlight.isNotEmpty) ...[
                  const SizedBox(height: 5),
                  Text(
                    typeHighlight,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: accent,
                    ),
                  ),
                ],
                if (card.location != null && card.location!.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(Icons.location_on_outlined, size: 14, color: Color(0xFF64748B)),
                      const SizedBox(width: 2),
                      Expanded(
                        child: Text(
                          card.location!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                        ),
                      ),
                    ],
                  ),
                ],
                if (card.description != null && card.description!.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    card.description!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: AppTheme.textSecondary(context), height: 1.3),
                  ),
                ],

                // Tags Chips Row
                if (cardTags.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: cardTags.map((tag) {
                      return Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: manageType.lightBgColor,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          tag,
                          style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: accent),
                        ),
                      );
                    }).toList(),
                  ),
                ],

                // Multiple Image Thumbnails Row
                if (card.images.length > 1) ...[
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 45,
                    child: ListView.builder(
                      scrollDirection: Axis.horizontal,
                      itemCount: card.images.length,
                      itemBuilder: (context, i) {
                        return Container(
                          margin: const EdgeInsets.only(right: 8),
                          width: 45,
                          height: 45,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.network(
                              card.images[i],
                              fit: BoxFit.cover,
                              errorBuilder: (context, error, stackTrace) => Container(color: Colors.grey[200]),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],

                const SizedBox(height: 12),
                const Divider(height: 1, color: Color(0xFFF1F5F9)),
                const SizedBox(height: 10),

                // Views & Time Row
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.remove_red_eye_outlined, size: 14, color: Color(0xFF64748B)),
                        const SizedBox(width: 4),
                        Text(
                          '${card.viewsCount}',
                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF64748B)),
                        ),
                        const SizedBox(width: 12),
                        const Icon(Icons.chat_bubble_outline_rounded, size: 13, color: Color(0xFF64748B)),
                        const SizedBox(width: 4),
                        Text(
                          '${card.reviewsCount}',
                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF64748B)),
                        ),
                      ],
                    ),
                    Text(
                      card.getTrFormattedTimeAgo(context),
                      style: const TextStyle(fontSize: 11, color: Color(0xFF94A3B8)),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                if (manageType == CardType.business) ...[
                  SizedBox(
                    width: double.infinity,
                    height: 38,
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => BusinessManageScreen(businessCard: card),
                          ),
                        ).then((_) {
                          if (mounted) _loadData();
                        });
                      },
                      icon: Icon(Icons.storefront_rounded, size: 16, color: accent),
                      label: Text(
                        context.trParams('manage_menu_offers_btn', {
                          'items': '${card.itemsCount}',
                          'posts': '${card.postsCount}',
                        }),
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: accent),
                      ),
                      style: OutlinedButton.styleFrom(
                        backgroundColor: manageType.lightBgColor,
                        side: BorderSide(color: accent.withValues(alpha: 0.4)),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],

                // 4 Action Buttons Row (Edit, Pause/Activate, Update/Repost, Delete)
                Row(
                  children: [
                    // 1. Edit
                    Expanded(
                      child: SizedBox(
                        height: 36,
                        child: OutlinedButton(
                          onPressed: () => _showCardModal(cardToEdit: card),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 2),
                            side: const BorderSide(color: Color(0xFFCBD5E1)),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(Icons.edit_outlined, size: 13, color: Color(0xFF334155)),
                                const SizedBox(width: 3),
                                Text(
                                  context.tr('edit'),
                                  style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: Color(0xFF334155)),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),

                    // 2. Pause / Activate
                    Expanded(
                      child: SizedBox(
                        height: 36,
                        child: OutlinedButton(
                          onPressed: card.isExpired
                              ? () => _repostOrUpdateCard(card)
                              : () => _toggleStatus(card),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 2),
                            side: BorderSide(
                              color: card.isActive ? const Color(0xFFFDE68A) : const Color(0xFFBBF7D0),
                            ),
                            backgroundColor: card.isActive ? const Color(0xFFFFFBEB) : const Color(0xFFF0FDF4),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  card.isActive ? Icons.pause_circle_outline_rounded : Icons.play_circle_outline_rounded,
                                  size: 13,
                                  color: card.isActive ? const Color(0xFFD97706) : const Color(0xFF166534),
                                ),
                                const SizedBox(width: 3),
                                Text(
                                  card.isActive ? context.tr('pause') : context.tr('active'),
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.bold,
                                    color: card.isActive ? const Color(0xFFD97706) : const Color(0xFF166534),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),

                    // 3. Update / Repost
                    Expanded(
                      child: SizedBox(
                        height: 36,
                        child: OutlinedButton(
                          onPressed: () => _repostOrUpdateCard(card),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 2),
                            backgroundColor: const Color(0xFFECFDF5),
                            side: const BorderSide(color: Color(0xFFA7F3D0)),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(Icons.arrow_upward_rounded, size: 13, color: Color(0xFF059669)),
                                const SizedBox(width: 3),
                                Text(
                                  context.tr('update'),
                                  style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: Color(0xFF059669)),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),

                    // 4. Delete
                    Expanded(
                      child: SizedBox(
                        height: 36,
                        child: OutlinedButton(
                          onPressed: () => _deleteCard(card),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 2),
                            backgroundColor: const Color(0xFFFEF2F2),
                            side: const BorderSide(color: Color(0xFFFCA5A5)),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(Icons.delete_outline_rounded, size: 13, color: Color(0xFFDC2626)),
                                const SizedBox(width: 3),
                                Text(
                                  context.tr('delete'),
                                  style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: Color(0xFFDC2626)),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryPickerFullScreen extends StatefulWidget {
  final List<CategoryModel> categories;
  final int targetType;
  final int? selectedCategoryId;
  final ValueChanged<List<CategoryModel>>? onCategoriesLoaded;

  const _CategoryPickerFullScreen({
    required this.categories,
    this.targetType = CategoryModel.typeLiveWork,
    this.selectedCategoryId,
    this.onCategoriesLoaded,
  });

  @override
  State<_CategoryPickerFullScreen> createState() => _CategoryPickerFullScreenState();
}

class _CategoryPickerFullScreenState extends State<_CategoryPickerFullScreen> {
  final TextEditingController _searchController = TextEditingController();
  late List<CategoryModel> _categories;
  bool _isLoading = false;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _categories = widget.categories
        .where((c) => c.matchesType(widget.targetType))
        .toList();
    if (_categories.isEmpty) {
      _loadCategories();
    }
  }

  Future<void> _loadCategories() async {
    setState(() => _isLoading = true);
    final loaded = await LiveWorkService.fetchCategories(type: widget.targetType);
    if (!mounted) return;
    setState(() {
      _categories = loaded.where((c) => c.matchesType(widget.targetType)).toList();
      _isLoading = false;
    });
    if (loaded.isNotEmpty) {
      widget.onCategoriesLoaded?.call(loaded);
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final primaryDark = AppTheme.primary(context);
    final filtered = _query.isEmpty
        ? _categories
        : _categories.where((c) => c.name.toLowerCase().contains(_query.toLowerCase())).toList();

    return Scaffold(
      backgroundColor: AppTheme.background(context),
      appBar: AppBar(
        backgroundColor: AppTheme.surface(context),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: Icon(Icons.close_rounded, color: AppTheme.textPrimary(context)),
        ),
        title: Text(
          context.tr('select_category'),
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.bold,
            color: AppTheme.textPrimary(context),
          ),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: AppTheme.divider(context)),
        ),
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: TextField(
                controller: _searchController,
                style: TextStyle(fontSize: 14, color: AppTheme.textPrimary(context)),
                onChanged: (value) => setState(() => _query = value.trim()),
                decoration: InputDecoration(
                  hintText: context.tr('search_categories_hint'),
                  hintStyle: TextStyle(color: AppTheme.textSecondary(context), fontSize: 13),
                  prefixIcon: Icon(Icons.search_rounded, color: AppTheme.textSecondary(context), size: 20),
                  suffixIcon: _query.isNotEmpty
                      ? IconButton(
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _query = '');
                          },
                          icon: Icon(Icons.close_rounded, color: AppTheme.textSecondary(context), size: 18),
                        )
                      : null,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  filled: true,
                  fillColor: AppTheme.surface(context),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: AppTheme.border(context)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: primaryDark, width: 1.5),
                  ),
                ),
              ),
            ),
            Expanded(
              child: _isLoading
                  ? Center(child: CircularProgressIndicator(color: primaryDark))
                  : filtered.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.category_outlined, size: 48, color: AppTheme.textSecondary(context)),
                                const SizedBox(height: 12),
                                Text(
                                  context.tr('no_categories_found'),
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: AppTheme.textSecondary(context),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 2, 16, 24),
                          itemCount: filtered.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 10),
                          itemBuilder: (context, index) {
                            final cat = filtered[index];
                            final bool isSelected = cat.id == widget.selectedCategoryId;
                            return Material(
                              color: isSelected
                                  ? primaryDark.withValues(alpha: AppTheme.isDark(context) ? 0.22 : 0.08)
                                  : AppTheme.surface(context),
                              borderRadius: BorderRadius.circular(14),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(14),
                                onTap: () => Navigator.pop(context, cat.id),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: isSelected ? primaryDark : AppTheme.border(context),
                                      width: isSelected ? 1.5 : 1,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 40,
                                        height: 40,
                                        decoration: BoxDecoration(
                                          color: AppTheme.isDark(context)
                                              ? const Color(0xFF134E4A)
                                              : const Color(0xFFE6F4F1),
                                          borderRadius: BorderRadius.circular(10),
                                        ),
                                        child: cat.imageUrl != null && cat.imageUrl!.isNotEmpty
                                            ? ClipRRect(
                                                borderRadius: BorderRadius.circular(10),
                                                child: Image.network(
                                                  cat.imageUrl!,
                                                  width: 40,
                                                  height: 40,
                                                  fit: BoxFit.cover,
                                                  errorBuilder: (_, _, _) => Icon(
                                                    Icons.work_outline_rounded,
                                                    color: primaryDark,
                                                    size: 20,
                                                  ),
                                                ),
                                              )
                                            : Icon(
                                                Icons.work_outline_rounded,
                                                color: primaryDark,
                                                size: 20,
                                              ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Text(
                                          cat.trName(context),
                                          style: TextStyle(
                                            fontSize: 15,
                                            fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                                            color: AppTheme.textPrimary(context),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Icon(
                                        isSelected ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                                        color: isSelected
                                            ? primaryDark
                                            : AppTheme.textSecondary(context).withValues(alpha: 0.45),
                                        size: 22,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }
}
