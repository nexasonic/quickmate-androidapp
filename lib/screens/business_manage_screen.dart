import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../core/api_service.dart';
import '../core/app_dialogs.dart';
import '../core/app_language.dart';
import '../core/app_theme.dart';
import '../models/card_type.dart';
import '../models/live_work_card_model.dart';
import '../models/subscription_models.dart';
import '../services/my_live_work_service.dart';
import '../services/subscription_service.dart';
import 'subscriptions_screen.dart';

class BusinessManageScreen extends StatefulWidget {
  final LiveWorkCardModel businessCard;
  final int initialTab;

  const BusinessManageScreen({
    super.key,
    required this.businessCard,
    this.initialTab = 0,
  });

  @override
  State<BusinessManageScreen> createState() => _BusinessManageScreenState();
}

class _BusinessManageScreenState extends State<BusinessManageScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  bool _isLoading = true;
  List<BusinessItemModel> _items = [];
  List<BusinessPostModel> _posts = [];
  SubscriptionOverview? _subscriptionOverview;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 2,
      vsync: this,
      initialIndex: widget.initialTab.clamp(0, 1),
    );
    _items = List.from(widget.businessCard.businessItems);
    _posts = List.from(widget.businessCard.businessPosts);
    _loadData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    final results = await Future.wait([
      MyLiveWorkService.fetchBusinessItems(widget.businessCard.id),
      MyLiveWorkService.fetchBusinessPosts(widget.businessCard.id),
      SubscriptionService.fetchOverview(),
    ]);
    if (!mounted) return;
    setState(() {
      _items = results[0] as List<BusinessItemModel>;
      _posts = results[1] as List<BusinessPostModel>;
      _subscriptionOverview = results[2] as SubscriptionOverview?;
      _isLoading = false;
    });
  }

  bool _ensureBusinessQuota(String resourceKey, {required bool isCreate}) {
    final overview = _subscriptionOverview;
    if (overview == null) return true;

    final active = overview.activeSubscription;
    final usage = overview.usageMap[resourceKey];
    if (active == null) {
      AppDialogs.showSubscriptionRequiredModal(
        context,
        isNoSubscription: true,
        message: context.tr('sub_required_manage_business'),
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
          message: context.trParams('business_limit_reached_msg', {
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
          message: context.trParams('business_limit_exceeded_msg', {
            'plan': active.trTitle,
            'limit': '${usage.limit}',
            'label': usage.trLabel,
            'used': '${usage.used}',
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

  void _showItemModal({BusinessItemModel? existing}) {
    if (!_ensureBusinessQuota('business_items', isCreate: existing == null)) return;
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final catCtrl = TextEditingController(text: existing?.category ?? '');
    final priceCtrl = TextEditingController(
      text: existing?.price != null ? existing!.price!.toStringAsFixed(0) : '',
    );
    final descCtrl = TextEditingController(text: existing?.description ?? '');
    bool isAvailable = existing?.isAvailable ?? true;
    File? pickedImage;
    bool removeImage = false;
    bool isSaving = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.surface(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) => StatefulBuilder(
        builder: (modalCtx, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            20,
            20,
            MediaQuery.of(modalCtx).viewInsets.bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  existing != null ? modalCtx.tr('edit_catalog_item') : modalCtx.tr('add_catalog_item'),
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textPrimary(context),
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: nameCtrl,
                  decoration: InputDecoration(
                    labelText: modalCtx.tr('item_name_req'),
                    hintText: modalCtx.tr('item_name_hint'),
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: catCtrl,
                        decoration: InputDecoration(
                          labelText: modalCtx.tr('category'),
                          hintText: modalCtx.tr('item_category_hint'),
                          border: const OutlineInputBorder(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: priceCtrl,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: modalCtx.tr('price_inr_label'),
                          hintText: modalCtx.tr('hint_250'),
                          border: const OutlineInputBorder(),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: descCtrl,
                  maxLines: 3,
                  decoration: InputDecoration(
                    labelText: modalCtx.tr('description'),
                    hintText: modalCtx.tr('item_desc_hint'),
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(modalCtx.tr('in_stock_available')),
                  value: isAvailable,
                  activeThumbColor: CardType.business.accentColor,
                  onChanged: (v) => setModalState(() => isAvailable = v),
                ),
                Row(
                  children: [
                    OutlinedButton.icon(
                      onPressed: () async {
                        final picker = ImagePicker();
                        final x = await picker.pickImage(
                          source: ImageSource.gallery,
                          maxWidth: 1024,
                          imageQuality: 80,
                        );
                        if (x != null) {
                          setModalState(() {
                            pickedImage = File(x.path);
                            removeImage = false;
                          });
                        }
                      },
                      icon: const Icon(Icons.photo_outlined, size: 18),
                      label: Text(pickedImage != null ? modalCtx.tr('image_selected') : modalCtx.tr('upload_photo')),
                    ),
                    if (existing?.imageUrl != null && !removeImage && pickedImage == null) ...[
                      const SizedBox(width: 8),
                      TextButton(
                        onPressed: () => setModalState(() => removeImage = true),
                        child: Text(modalCtx.tr('remove_photo'), style: const TextStyle(color: Colors.red)),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: CardType.business.accentColor,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: isSaving
                        ? null
                        : () async {
                            final name = nameCtrl.text.trim();
                            if (name.isEmpty) {
                              AppDialogs.showToastModal(modalCtx, message: modalCtx.tr('enter_item_name'));
                              return;
                            }
                            setModalState(() => isSaving = true);
                            final res = await MyLiveWorkService.saveBusinessItem(
                              businessCardId: widget.businessCard.id,
                              itemId: existing?.id,
                              name: name,
                              category: catCtrl.text.trim().isNotEmpty ? catCtrl.text.trim() : null,
                              price: double.tryParse(priceCtrl.text.trim()),
                              description: descCtrl.text.trim().isNotEmpty ? descCtrl.text.trim() : null,
                              isAvailable: isAvailable,
                              image: pickedImage,
                              removeImage: removeImage,
                            );
                            if (res.success) {
                              if (sheetCtx.mounted) Navigator.pop(sheetCtx);
                              _loadData();
                            } else if (res.isSubscriptionError) {
                              if (sheetCtx.mounted) Navigator.pop(sheetCtx);
                              if (mounted) _handleSubscriptionResponseError(res);
                            } else {
                              if (sheetCtx.mounted) setModalState(() => isSaving = false);
                              if (mounted) {
                                AppDialogs.showToastModal(
                                  context,
                                  message: res.message.isNotEmpty ? res.message : context.tr('failed_save_item'),
                                  icon: Icons.error_outline_rounded,
                                  iconColor: Colors.redAccent,
                                  iconBgColor: const Color(0xFFFEE2E2),
                                );
                              }
                            }
                          },
                    child: Text(existing != null ? modalCtx.tr('save_item') : modalCtx.tr('add_item')),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showPostModal({BusinessPostModel? existing}) {
    if (!_ensureBusinessQuota('business_posts', isCreate: existing == null)) return;
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final badgeCtrl = TextEditingController(text: existing?.badgeText ?? '');
    final descCtrl = TextEditingController(text: existing?.description ?? '');
    String postType = existing?.postType ?? 'offer';
    bool isActive = existing?.isActive ?? true;
    File? pickedImage;
    bool removeImage = false;
    bool isSaving = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.surface(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) => StatefulBuilder(
        builder: (modalCtx, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            20,
            20,
            MediaQuery.of(modalCtx).viewInsets.bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  existing != null ? modalCtx.tr('edit_offer_post') : modalCtx.tr('create_offer_update'),
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textPrimary(context),
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: titleCtrl,
                  decoration: InputDecoration(
                    labelText: modalCtx.tr('offer_post_title_req'),
                    hintText: modalCtx.tr('offer_title_hint'),
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: postType,
                        decoration: InputDecoration(
                          labelText: modalCtx.tr('type_label'),
                          border: const OutlineInputBorder(),
                        ),
                        items: [
                          DropdownMenuItem(value: 'offer', child: Text(modalCtx.tr('post_type_offer'))),
                          DropdownMenuItem(value: 'deal', child: Text(modalCtx.tr('post_type_deal'))),
                          DropdownMenuItem(value: 'update', child: Text(modalCtx.tr('post_type_update'))),
                          DropdownMenuItem(value: 'announcement', child: Text(modalCtx.tr('announcement'))),
                        ],
                        onChanged: (v) {
                          if (v != null) setModalState(() => postType = v);
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: badgeCtrl,
                        decoration: InputDecoration(
                          labelText: modalCtx.tr('badge_text_label'),
                          hintText: modalCtx.tr('badge_text_hint'),
                          border: const OutlineInputBorder(),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: descCtrl,
                  maxLines: 3,
                  decoration: InputDecoration(
                    labelText: modalCtx.tr('description_req'),
                    hintText: modalCtx.tr('offer_desc_hint'),
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(modalCtx.tr('active_visible')),
                  value: isActive,
                  activeThumbColor: CardType.business.accentColor,
                  onChanged: (v) => setModalState(() => isActive = v),
                ),
                OutlinedButton.icon(
                  onPressed: () async {
                    final picker = ImagePicker();
                    final x = await picker.pickImage(
                      source: ImageSource.gallery,
                      maxWidth: 1024,
                      imageQuality: 80,
                    );
                    if (x != null) {
                      setModalState(() {
                        pickedImage = File(x.path);
                        removeImage = false;
                      });
                    }
                  },
                  icon: const Icon(Icons.photo_outlined, size: 18),
                  label: Text(pickedImage != null ? modalCtx.tr('banner_selected') : modalCtx.tr('upload_banner_photo')),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFF97316),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: isSaving
                        ? null
                        : () async {
                            final title = titleCtrl.text.trim();
                            final desc = descCtrl.text.trim();
                            if (title.isEmpty || desc.isEmpty) {
                              AppDialogs.showToastModal(modalCtx, message: modalCtx.tr('title_desc_required'));
                              return;
                            }
                            setModalState(() => isSaving = true);
                            final res = await MyLiveWorkService.saveBusinessPost(
                              businessCardId: widget.businessCard.id,
                              postId: existing?.id,
                              title: title,
                              description: desc,
                              postType: postType,
                              badgeText: badgeCtrl.text.trim().isNotEmpty ? badgeCtrl.text.trim() : null,
                              isActive: isActive,
                              image: pickedImage,
                              removeImage: removeImage,
                            );
                            if (res.success) {
                              if (sheetCtx.mounted) Navigator.pop(sheetCtx);
                              _loadData();
                            } else if (res.isSubscriptionError) {
                              if (sheetCtx.mounted) Navigator.pop(sheetCtx);
                              if (mounted) _handleSubscriptionResponseError(res);
                            } else {
                              if (sheetCtx.mounted) setModalState(() => isSaving = false);
                              if (mounted) {
                                AppDialogs.showToastModal(
                                  context,
                                  message: res.message.isNotEmpty ? res.message : context.tr('failed_publish_post'),
                                  icon: Icons.error_outline_rounded,
                                  iconColor: Colors.redAccent,
                                  iconBgColor: const Color(0xFFFEE2E2),
                                );
                              }
                            }
                          },
                    child: Text(existing != null ? modalCtx.tr('save_post') : modalCtx.tr('publish_offer_post')),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final accent = CardType.business.accentColor;
    return Scaffold(
      backgroundColor: AppTheme.background(context),
      appBar: AppBar(
        backgroundColor: accent,
        foregroundColor: Colors.white,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.businessCard.businessName ?? widget.businessCard.title,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            Text(context.tr('manage_products_menu_offers'), style: const TextStyle(fontSize: 11, color: Colors.white70)),
          ],
        ),
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: Colors.white,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          tabs: [
            Tab(text: '${context.tr('items_and_menu')} (${_items.length})'),
            Tab(text: '${context.tr('offers_and_posts')} (${_posts.length})'),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: accent,
        foregroundColor: Colors.white,
        onPressed: () {
          if (_tabController.index == 0) {
            _showItemModal();
          } else {
            _showPostModal();
          }
        },
        icon: const Icon(Icons.add_rounded),
        label: AnimatedBuilder(
          animation: _tabController,
          builder: (_, _) => Text(_tabController.index == 0 ? context.tr('add_item') : context.tr('add_offer')),
        ),
      ),
      body: _isLoading
          ? Center(child: CircularProgressIndicator(color: accent))
          : Column(
              children: [
                if (_subscriptionOverview != null) _buildQuotaBanner(accent),
                Expanded(
                  child: TabBarView(
                    controller: _tabController,
                    children: [
                      _buildItemsTab(accent),
                      _buildPostsTab(),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildQuotaBanner(Color accent) {
    final overview = _subscriptionOverview!;
    final active = overview.activeSubscription;
    final itemsU = overview.usageMap['business_items'];
    final postsU = overview.usageMap['business_posts'];
    final hasSub = active != null;

    return InkWell(
      onTap: () async {
        await Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const SubscriptionsScreen()),
        );
        if (mounted) _loadData();
      },
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: AppTheme.surface(context),
          border: Border(bottom: BorderSide(color: AppTheme.border(context))),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                !hasSub
                    ? context.tr('no_active_plan_banner')
                    : context.trParams('business_usage_banner', {
                        'plan': active.trTitle,
                        'itemsUsed': '${itemsU?.used ?? _items.length}',
                        'itemsLimit': itemsU?.isUnlimited == true ? '∞' : '${itemsU?.limit ?? 0}',
                        'postsUsed': '${postsU?.used ?? _posts.length}',
                        'postsLimit': postsU?.isUnlimited == true ? '∞' : '${postsU?.limit ?? 0}',
                      }),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: !hasSub ? Colors.redAccent : AppTheme.textPrimary(context),
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              !hasSub ? context.tr('subscribe_arrow') : context.tr('upgrade'),
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: accent,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _deleteEntry(Future<ApiResponse> Function() deleteFn) async {
    final res = await deleteFn();
    if (!mounted) return;
    if (res.success) {
      _loadData();
    } else if (res.isSubscriptionError) {
      _handleSubscriptionResponseError(res);
    } else {
      AppDialogs.showToastModal(
        context,
        message: res.message.isNotEmpty ? res.message : context.tr('unable_delete_item'),
        icon: Icons.error_outline_rounded,
        iconColor: Colors.redAccent,
        iconBgColor: const Color(0xFFFEE2E2),
      );
    }
  }

  Widget _buildItemsTab(Color accent) {
    if (_items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            context.tr('no_menu_items_yet'),
            textAlign: TextAlign.center,
            style: TextStyle(color: AppTheme.textSecondary(context)),
          ),
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
        itemCount: _items.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          final item = _items[index];
          return Card(
            color: AppTheme.surface(context),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            child: ListTile(
              leading: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: item.imageUrl != null
                    ? Image.network(item.imageUrl!, width: 52, height: 52, fit: BoxFit.cover)
                    : Container(
                        width: 52,
                        height: 52,
                        color: const Color(0xFFFFFBEB),
                        child: Icon(Icons.inventory_2_outlined, color: accent),
                      ),
              ),
              title: Text(item.name, style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text(
                [
                  if (item.formattedPrice != null) item.formattedPrice!,
                  if (item.category != null && item.category!.isNotEmpty) item.category!,
                  item.isAvailable ? context.tr('available') : context.tr('out_of_stock'),
                ].join(' • '),
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(Icons.edit_outlined, size: 20),
                    onPressed: () => _showItemModal(existing: item),
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent, size: 20),
                    onPressed: () => _deleteEntry(
                      () => MyLiveWorkService.deleteBusinessItem(widget.businessCard.id, item.id),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildPostsTab() {
    if (_posts.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            context.tr('no_offers_posts_yet'),
            textAlign: TextAlign.center,
            style: TextStyle(color: AppTheme.textSecondary(context)),
          ),
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
        itemCount: _posts.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          final post = _posts[index];
          return Card(
            color: AppTheme.surface(context),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            child: ListTile(
              leading: post.imageUrl != null
                  ? ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Image.network(post.imageUrl!, width: 52, height: 52, fit: BoxFit.cover),
                    )
                  : Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF7ED),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.local_offer_outlined, color: Color(0xFFF97316)),
                    ),
              title: Text(post.title, style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text('${post.badgeText ?? AppLanguage.translateBadgeText(post.postType)} • ${post.description ?? ""}'),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(Icons.edit_outlined, size: 20),
                    onPressed: () => _showPostModal(existing: post),
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent, size: 20),
                    onPressed: () => _deleteEntry(
                      () => MyLiveWorkService.deleteBusinessPost(widget.businessCard.id, post.id),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
