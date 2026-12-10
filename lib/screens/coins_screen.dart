import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/api_config.dart';
import '../core/app_dialogs.dart';
import '../core/app_language.dart';
import '../core/app_theme.dart';
import '../login_screen.dart';
import '../models/coin_models.dart';
import '../services/auth_service.dart';
import '../services/coin_service.dart';

class CoinsScreen extends StatefulWidget {
  final int initialTab;

  const CoinsScreen({super.key, this.initialTab = 0});

  @override
  State<CoinsScreen> createState() => _CoinsScreenState();
}

class _CoinsScreenState extends State<CoinsScreen> {
  bool _isLoading = true;
  bool _isRedeeming = false;
  late int _activeTab; // 0 = Purchase, 1 = Purchased Cards, 2 = History
  bool _affordableOnly = false;
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();

  CoinSummary? _summary;
  List<GiftCardItem> _giftCards = [];
  List<PurchasedGiftCardItem> _purchasedCards = [];

  @override
  void initState() {
    super.initState();
    _activeTab = widget.initialTab.clamp(0, 2);
    if (AuthService.isLoggedIn()) {
      _loadAll();
    } else {
      _isLoading = false;
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    setState(() => _isLoading = true);

    final results = await Future.wait([
      CoinService.fetchSummary(),
      CoinService.fetchGiftCards(),
      CoinService.fetchPurchasedCards(),
    ]);

    if (!mounted) return;
    setState(() {
      _summary = results[0] as CoinSummary?;
      _giftCards = (results[1] as List<GiftCardItem>)
          .where((c) => c.availableCouponsCount > 0)
          .toList();
      _purchasedCards = results[2] as List<PurchasedGiftCardItem>;
      _isLoading = false;
    });
  }

  List<GiftCardItem> get _filteredGiftCards {
    final balance = _summary?.coinsBalance ?? 0;
    final q = _searchQuery.trim().toLowerCase();
    return _giftCards.where((c) {
      if (c.availableCouponsCount <= 0) return false;
      if (_affordableOnly && c.coinsRequired > balance) return false;
      if (q.isEmpty) return true;
      return '${c.title} ${c.brandName ?? ''} ${c.description}'
          .toLowerCase()
          .contains(q);
    }).toList();
  }

  List<PurchasedGiftCardItem> get _filteredPurchasedCards {
    final q = _searchQuery.trim().toLowerCase();
    if (q.isEmpty) return _purchasedCards;
    return _purchasedCards.where((c) {
      return '${c.title} ${c.brandName ?? ''} ${c.description} ${c.code}'
          .toLowerCase()
          .contains(q);
    }).toList();
  }

  void _copyCouponCode(String code) {
    Clipboard.setData(ClipboardData(text: code));
    AppDialogs.showToastModal(
      context,
      message: context.trParams('coupon_copied', {'code': code}),
    );
  }

  void _showTermsSheet({
    required String title,
    required String description,
    required String terms,
  }) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppTheme.surface(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppTheme.border(sheetCtx),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                title,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.textPrimary(sheetCtx),
                ),
              ),
              if (description.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  description,
                  style: TextStyle(
                    fontSize: 13,
                    color: AppTheme.textSecondary(sheetCtx),
                  ),
                ),
              ],
              const SizedBox(height: 14),
              Text(
                context.tr('offer_terms_conditions'),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.primary(sheetCtx),
                ),
              ),
              const SizedBox(height: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 240),
                child: SingleChildScrollView(
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppTheme.background(sheetCtx),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppTheme.border(sheetCtx)),
                    ),
                    child: Text(
                      terms,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.45,
                        color: AppTheme.textPrimary(sheetCtx),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primary(sheetCtx),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: () => Navigator.pop(sheetCtx),
                  child: Text(context.tr('close')),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showEarningRulesSheet() {
    final rules = _summary?.rules ?? const CoinRules();
    showModalBottomSheet(
      context: context,
      backgroundColor: AppTheme.surface(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppTheme.border(sheetCtx),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                context.tr('how_to_earn_coins'),
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.textPrimary(sheetCtx),
                ),
              ),
              const SizedBox(height: 14),
              _buildRuleRow(
                sheetCtx,
                Icons.flash_on_rounded,
                const Color(0xFF2563EB),
                sheetCtx.tr('rule_live_work_card'),
                sheetCtx.trParams('rule_live_work_desc', {
                  'coins': '${rules.liveWorkRewardCoins}',
                  'hours': '${rules.liveWorkCooldownHours}',
                }),
              ),
              _buildRuleRow(
                sheetCtx,
                Icons.build_circle_outlined,
                const Color(0xFF0D9488),
                sheetCtx.tr('rule_role_cards_title'),
                sheetCtx.trParams('rule_role_cards_desc', {
                  'coins': '${rules.otherCardRewardCoins}',
                  'days': '${rules.otherCardCooldownDays}',
                }),
              ),
              _buildRuleRow(
                sheetCtx,
                Icons.storefront_rounded,
                const Color(0xFFD97706),
                sheetCtx.tr('business_card_title'),
                sheetCtx.trParams('rule_role_cards_desc', {
                  'coins': '${rules.businessCardRewardCoins}',
                  'days': '${rules.businessCardCooldownDays}',
                }),
              ),
              _buildRuleRow(
                sheetCtx,
                Icons.verified_user_rounded,
                const Color(0xFF7C3AED),
                sheetCtx.tr('rule_kyc_title'),
                sheetCtx.trParams('rule_kyc_desc', {
                  'coins': '${rules.verificationRewardCoins}',
                }),
              ),
              _buildRuleRow(
                sheetCtx,
                Icons.group_add_rounded,
                const Color(0xFF16A34A),
                sheetCtx.tr('refer_and_earn'),
                sheetCtx.trParams('rule_refer_desc', {
                  'firstCoins': '${rules.referralFirstCardRewardCoins}',
                  'kycCoins': '${rules.referralVerifiedRewardCoins}',
                }),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRuleRow(
    BuildContext context,
    IconData icon,
    Color color,
    String title,
    String subtitle,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 20),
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
                    fontSize: 13.5,
                    color: AppTheme.textPrimary(context),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 12,
                    color: AppTheme.textSecondary(context),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmAndRedeem(GiftCardItem card) async {
    final balance = _summary?.coinsBalance ?? 0;
    if (balance < card.coinsRequired) {
      AppDialogs.showToastModal(
        context,
        message: context.trParams('insufficient_coins_need', {
          'coins': '${card.coinsRequired}',
        }),
        icon: Icons.warning_amber_rounded,
        iconColor: Colors.orange,
      );
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dlgCtx) => AlertDialog(
        backgroundColor: AppTheme.surface(dlgCtx),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: AppTheme.border(dlgCtx)),
        ),
        title: Text(
          context.tr('confirm_redeem'),
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: AppTheme.textPrimary(dlgCtx),
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              dlgCtx.trParams('confirm_redeem_card', {
                'title': card.title,
                'coins': '${card.coinsRequired}',
              }),
              style: TextStyle(color: AppTheme.textPrimary(dlgCtx), fontSize: 14),
            ),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppTheme.background(dlgCtx),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppTheme.border(dlgCtx)),
              ),
              child: Text(
                card.termsConditions,
                maxLines: 5,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  color: AppTheme.textSecondary(dlgCtx),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dlgCtx, false),
            child: Text(
              context.tr('cancel'),
              style: TextStyle(color: AppTheme.textSecondary(dlgCtx)),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primary(dlgCtx),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () => Navigator.pop(dlgCtx, true),
            child: Text(context.tr('redeem_now')),
          ),
        ],
      ),
    );

    if (confirmed != true || _isRedeeming) return;

    setState(() => _isRedeeming = true);
    final res = await CoinService.redeemGiftCard(card.id);
    if (!mounted) return;
    setState(() => _isRedeeming = false);

    if (res.success) {
      final couponMap = res.data is Map<String, dynamic>
          ? (res.data['coupon'] as Map<String, dynamic>?)
          : null;
      final unlockedCode = couponMap?['code']?.toString() ?? '';
      await _loadAll();
      if (!mounted) return;
      setState(() => _activeTab = 1);
      AppDialogs.showToastModal(
        context,
        message: unlockedCode.isNotEmpty
            ? context.trParams('redeemed_coupon_code', {'code': unlockedCode})
            : res.message,
      );
    } else {
      AppDialogs.showToastModal(
        context,
        message: res.message,
        icon: Icons.error_outline_rounded,
        iconColor: Colors.redAccent,
      );
    }
  }

  Widget _buildGuestPromptScreen() {
    final primaryDark = AppTheme.primary(context);
    return Scaffold(
      backgroundColor: AppTheme.background(context),
      appBar: AppBar(
        backgroundColor: AppTheme.appBarBg(context),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          context.tr('nexa_coins'),
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: AppTheme.isDark(context)
                      ? const Color(0xFF134E4A)
                      : const Color(0xFFE6F4F1),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.monetization_on_outlined, size: 54, color: primaryDark),
              ),
              const SizedBox(height: 20),
              Text(
                context.tr('sign_in_required'),
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.textPrimary(context),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                context.tr('sign_in_coins_desc'),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  color: AppTheme.textSecondary(context),
                ),
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: primaryDark,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                onPressed: () async {
                  final ok = await Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const LoginScreen()),
                  );
                  if (ok == true && mounted) {
                    _loadAll();
                  }
                },
                child: Text(context.tr('login')),
              ),
            ],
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

    final isDark = AppTheme.isDark(context);
    final primaryDark = AppTheme.primary(context);

    return Scaffold(
      backgroundColor: AppTheme.background(context),
      appBar: AppBar(
        backgroundColor: AppTheme.appBarBg(context),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          context.tr('nexa_coins'),
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            tooltip: context.tr('how_to_earn_coins'),
            icon: const Icon(Icons.info_outline_rounded, color: Colors.white),
            onPressed: _showEarningRulesSheet,
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadAll,
        color: primaryDark,
        child: _isLoading
            ? Center(child: CircularProgressIndicator(color: primaryDark))
            : SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildWalletHero(isDark),
                    const SizedBox(height: 16),
                    _buildTabSelector(context),
                    const SizedBox(height: 14),
                    if (_activeTab != 2) ...[
                      _buildSearchBar(context),
                      const SizedBox(height: 14),
                    ],
                    if (_activeTab == 0) _buildPurchaseSection(context),
                    if (_activeTab == 1) _buildPurchasedSection(context),
                    if (_activeTab == 2) _buildHistorySection(context),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _buildWalletHero(bool isDark) {
    final balance = _summary?.coinsBalance ?? 0;
    final earned = _summary?.coinsEarned ?? 0;
    final redeemed = _summary?.coinsRedeemed ?? 0;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? [const Color(0xFF042F2E), const Color(0xFF0F172A)]
              : [const Color(0xFF064E3B), const Color(0xFF0D9488)],
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.12),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.monetization_on_rounded, color: Color(0xFFFCD34D), size: 16),
                    const SizedBox(width: 6),
                    Text(
                      context.tr('coins_balance'),
                      style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: _showEarningRulesSheet,
                icon: const Icon(Icons.help_outline_rounded, color: Colors.white70, size: 16),
                label: Text(
                  context.tr('earn_rules'),
                  style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '$balance',
            style: const TextStyle(
              fontSize: 38,
              fontWeight: FontWeight.w900,
              color: Colors.white,
              height: 1.1,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.tr('coins_earned'),
                        style: const TextStyle(color: Colors.white70, fontSize: 11),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '+$earned',
                        style: const TextStyle(
                          color: Color(0xFF6EE7B7),
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.tr('coins_redeemed'),
                        style: const TextStyle(color: Colors.white70, fontSize: 11),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '-$redeemed',
                        style: const TextStyle(
                          color: Color(0xFFFDE68A),
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTabSelector(BuildContext context) {
    final tabs = [
      (0, '${context.tr('purchase_cards')} (${_giftCards.length})'),
      (1, '${context.tr('purchased_cards')} (${_purchasedCards.length})'),
      (2, context.tr('coins_history_10')),
    ];

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppTheme.surface(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.border(context)),
      ),
      child: Row(
        children: tabs.map((t) {
          final selected = _activeTab == t.$1;
          return Expanded(
            child: GestureDetector(
              onTap: () => setState(() => _activeTab = t.$1),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
                decoration: BoxDecoration(
                  color: selected ? AppTheme.primary(context) : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    t.$2,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.bold,
                      color: selected ? Colors.white : AppTheme.textSecondary(context),
                    ),
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildSearchBar(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Container(
            decoration: BoxDecoration(
              color: AppTheme.surface(context),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppTheme.border(context)),
            ),
            child: TextField(
              controller: _searchController,
              onChanged: (val) => setState(() => _searchQuery = val),
              style: TextStyle(color: AppTheme.textPrimary(context), fontSize: 14),
              decoration: InputDecoration(
                hintText: _activeTab == 0
                    ? context.tr('search_gift_cards')
                    : context.tr('search_purchased_cards'),
                hintStyle: TextStyle(color: AppTheme.textSecondary(context), fontSize: 13),
                prefixIcon: Icon(Icons.search_rounded, color: AppTheme.textSecondary(context)),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: Icon(Icons.close_rounded, color: AppTheme.textSecondary(context), size: 18),
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _searchQuery = '');
                        },
                      )
                    : null,
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(vertical: 13),
              ),
            ),
          ),
        ),
        if (_activeTab == 0) ...[
          const SizedBox(width: 8),
          FilterChip(
            label: Text(
              context.tr('affordable'),
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: _affordableOnly ? Colors.white : AppTheme.textPrimary(context),
              ),
            ),
            selected: _affordableOnly,
            selectedColor: AppTheme.primary(context),
            backgroundColor: AppTheme.surface(context),
            checkmarkColor: Colors.white,
            side: BorderSide(color: AppTheme.border(context)),
            onSelected: (val) => setState(() => _affordableOnly = val),
          ),
        ],
      ],
    );
  }

  Widget _buildPurchaseSection(BuildContext context) {
    final items = _filteredGiftCards;
    final balance = _summary?.coinsBalance ?? 0;

    if (items.isEmpty) {
      return _buildEmptyState(
        context,
        icon: Icons.card_giftcard_rounded,
        title: context.tr('no_gift_cards_available'),
        subtitle: context.tr('no_gift_cards_desc'),
      );
    }

    return Column(
      children: items.map((card) {
        final canAfford = balance >= card.coinsRequired;
        final imageUrl = card.imageUrl != null && card.imageUrl!.isNotEmpty
            ? ApiConfig.fixImageUrl(card.imageUrl)
            : '';

        return Container(
          margin: const EdgeInsets.only(bottom: 14),
          decoration: BoxDecoration(
            color: AppTheme.surface(context),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppTheme.border(context)),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                height: 120,
                width: double.infinity,
                color: AppTheme.isDark(context) ? const Color(0xFF0F172A) : const Color(0xFFECFDF5),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (imageUrl.isNotEmpty)
                      Image.network(
                        imageUrl,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => Center(
                          child: Icon(Icons.card_giftcard_rounded, size: 48, color: AppTheme.primary(context)),
                        ),
                      )
                    else
                      Center(
                        child: Icon(Icons.card_giftcard_rounded, size: 48, color: AppTheme.primary(context)),
                      ),
                    Positioned(
                      top: 10,
                      left: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.72),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.monetization_on_rounded, color: Color(0xFFFCD34D), size: 14),
                            const SizedBox(width: 4),
                            Text(
                              context.trParams('coins_count', {
                                'coins': '${card.coinsRequired}',
                              }),
                              style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Positioned(
                      top: 10,
                      right: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: const Color(0xFF16A34A),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          context.trParams('left_count', {
                            'count': '${card.availableCouponsCount}',
                          }),
                          style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (card.brandName != null && card.brandName!.isNotEmpty)
                      Text(
                        card.brandName!.toUpperCase(),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.8,
                          color: AppTheme.primary(context),
                        ),
                      ),
                    const SizedBox(height: 2),
                    Text(
                      card.title,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textPrimary(context),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      card.description,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        color: AppTheme.textSecondary(context),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        TextButton(
                          onPressed: () => _showTermsSheet(
                            title: card.title,
                            description: card.description,
                            terms: card.termsConditions,
                          ),
                          child: Text(
                            context.tr('offer_terms_short'),
                            style: TextStyle(
                              color: AppTheme.primary(context),
                              fontWeight: FontWeight.w600,
                              fontSize: 12.5,
                            ),
                          ),
                        ),
                        const Spacer(),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: canAfford ? AppTheme.primary(context) : Colors.grey.shade400,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          onPressed: _isRedeeming ? null : () => _confirmAndRedeem(card),
                          child: Text(
                            canAfford
                                ? '${context.tr('redeem')} • ${card.coinsRequired}'
                                : context.trParams('need_more_coins', {
                                    'count': '${card.coinsRequired - balance}',
                                  }),
                            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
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
      }).toList(),
    );
  }

  Widget _buildPurchasedSection(BuildContext context) {
    final items = _filteredPurchasedCards;
    if (items.isEmpty) {
      return _buildEmptyState(
        context,
        icon: Icons.confirmation_number_outlined,
        title: context.tr('no_purchased_cards'),
        subtitle: context.tr('no_purchased_cards_desc'),
      );
    }

    return Column(
      children: items.map((item) {
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppTheme.surface(context),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppTheme.border(context)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: AppTheme.isDark(context)
                          ? const Color(0xFF064E3B)
                          : const Color(0xFFDCFCE7),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.confirmation_number_rounded,
                      color: AppTheme.primary(context),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (item.brandName != null && item.brandName!.isNotEmpty)
                          Text(
                            item.brandName!.toUpperCase(),
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.primary(context),
                            ),
                          ),
                        Text(
                          item.title,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.textPrimary(context),
                          ),
                        ),
                        Text(
                          context.trParams('redeemed_item_meta', {
                            'time': item.trRedeemedAtHuman,
                            'coins': '${item.coinsSpent}',
                          }),
                          style: TextStyle(
                            fontSize: 11.5,
                            color: AppTheme.textSecondary(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: AppTheme.isDark(context)
                      ? const Color(0xFF0F172A)
                      : const Color(0xFFECFDF5),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppTheme.primary(context).withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            context.tr('coupon_code'),
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.primary(context),
                            ),
                          ),
                          const SizedBox(height: 2),
                          SelectableText(
                            item.code,
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.0,
                              color: AppTheme.textPrimary(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.primary(context),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      onPressed: () => _copyCouponCode(item.code),
                      icon: const Icon(Icons.copy_rounded, size: 15),
                      label: Text(context.tr('copy'), style: const TextStyle(fontSize: 12)),
                    ),
                  ],
                ),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => _showTermsSheet(
                    title: item.title,
                    description: item.description,
                    terms: item.termsConditions,
                  ),
                  child: Text(
                    context.tr('offer_terms_short'),
                    style: TextStyle(
                      color: AppTheme.primary(context),
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildHistorySection(BuildContext context) {
    final txs = _summary?.transactions ?? [];
    if (txs.isEmpty) {
      return _buildEmptyState(
        context,
        icon: Icons.history_rounded,
        title: context.tr('no_coin_history'),
        subtitle: context.tr('no_coin_history_desc'),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: AppTheme.surface(context),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.border(context)),
      ),
      child: Column(
        children: List.generate(txs.length, (i) {
          final tx = txs[i];
          final showDivider = i < txs.length - 1;
          return Column(
            children: [
              ListTile(
                leading: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: tx.isCredit
                        ? (AppTheme.isDark(context) ? const Color(0xFF064E3B) : const Color(0xFFDCFCE7))
                        : (AppTheme.isDark(context) ? const Color(0xFF7F1D1D) : const Color(0xFFFEE2E2)),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    tx.isCredit ? Icons.add_circle_outline_rounded : Icons.card_giftcard_rounded,
                    color: tx.isCredit ? const Color(0xFF16A34A) : const Color(0xFFEF4444),
                    size: 20,
                  ),
                ),
                title: Text(
                  tx.trActionLabel,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                    color: AppTheme.textPrimary(context),
                  ),
                ),
                subtitle: Text(
                  context.trParams('tx_meta_balance', {
                    'desc': tx.description,
                    'time': tx.trCreatedAtHuman,
                    'balance': '${tx.balanceAfter}',
                  }),
                  style: TextStyle(fontSize: 11.5, color: AppTheme.textSecondary(context)),
                ),
                isThreeLine: true,
                trailing: Text(
                  '${tx.isCredit ? '+' : '-'}${tx.amount}',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                    color: tx.isCredit ? const Color(0xFF16A34A) : const Color(0xFFEF4444),
                  ),
                ),
              ),
              if (showDivider)
                Divider(height: 1, indent: 68, endIndent: 16, color: AppTheme.divider(context)),
            ],
          );
        }),
      ),
    );
  }

  Widget _buildEmptyState(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 36),
      decoration: BoxDecoration(
        color: AppTheme.surface(context),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.border(context)),
      ),
      child: Column(
        children: [
          Icon(icon, size: 46, color: AppTheme.textSecondary(context)),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: AppTheme.textPrimary(context),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              color: AppTheme.textSecondary(context),
            ),
          ),
        ],
      ),
    );
  }
}
