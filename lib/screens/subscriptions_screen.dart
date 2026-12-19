import 'dart:async';

import 'package:flutter/material.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

import '../core/app_dialogs.dart';
import '../core/app_language.dart';
import '../core/app_theme.dart';
import '../login_screen.dart';
import '../models/subscription_models.dart';
import '../services/auth_service.dart';
import '../services/play_billing_service.dart';
import '../services/subscription_service.dart';

class SubscriptionsScreen extends StatefulWidget {
  const SubscriptionsScreen({super.key});

  @override
  State<SubscriptionsScreen> createState() => _SubscriptionsScreenState();
}

class _SubscriptionsScreenState extends State<SubscriptionsScreen> {
  bool _isLoading = true;
  bool _isProcessing = false;
  SubscriptionOverview? _overview;
  int? _pendingPlanId;
  bool _restoreRequested = false;
  List<ProductDetails> _storeProducts = [];
  late final PlayBillingClient _billingClient;
  StreamSubscription<List<PurchaseDetails>>? _purchaseSubscription;

  @override
  void initState() {
    super.initState();
    _billingClient = PlayBillingService.client;
    _listenToPurchaseStream();

    if (AuthService.isLoggedIn()) {
      _loadOverview();
    } else {
      _isLoading = false;
    }
  }

  @override
  void dispose() {
    _purchaseSubscription?.cancel();
    super.dispose();
  }

  void _listenToPurchaseStream() {
    try {
      _purchaseSubscription = _billingClient.purchaseStream.listen(
        _handlePurchaseUpdates,
        onError: (Object error) {
          if (!mounted) return;
          setState(() {
            _isProcessing = false;
            _pendingPlanId = null;
            _restoreRequested = false;
          });
          AppDialogs.showToastModal(
            context,
            message: context.tr('payment_not_completed'),
            icon: Icons.error_outline_rounded,
            iconColor: Colors.redAccent,
          );
        },
      );
    } catch (_) {
      // Safe no-op in headless widget test environments without platform channels.
    }
  }

  Future<void> _loadOverview() async {
    setState(() => _isLoading = true);
    final data = await SubscriptionService.fetchOverview();
    if (!mounted) return;

    await _loadPlayStoreProducts(data);
    if (!mounted) return;

    setState(() {
      _overview = data;
      _isLoading = false;
    });
  }

  Future<void> _loadPlayStoreProducts(SubscriptionOverview? overview) async {
    final available = await _billingClient.isAvailable();
    if (!mounted) return;

    if (!available || overview == null) {
      _storeProducts = [];
      return;
    }

    final productIds = overview.plans
        .where((p) => !p.isFree && (p.googlePlayProductId?.isNotEmpty ?? false))
        .map((p) => p.googlePlayProductId!)
        .toSet();

    if (productIds.isEmpty) {
      _storeProducts = [];
      return;
    }

    try {
      final response = await _billingClient.queryProductDetails(productIds);
      if (!mounted) return;
      _storeProducts = response.productDetails;
    } catch (_) {
      _storeProducts = [];
    }
  }

  Future<void> _handlePurchaseUpdates(List<PurchaseDetails> purchases) async {
    if (purchases.isEmpty && _restoreRequested && mounted) {
      setState(() {
        _isProcessing = false;
        _restoreRequested = false;
      });
      AppDialogs.showToastModal(
        context,
        message: context.tr('no_restorable_purchases'),
        icon: Icons.info_outline_rounded,
        iconColor: Colors.orange,
      );
      return;
    }

    for (final purchase in purchases) {
      if (!mounted) return;

      switch (purchase.status) {
        case PurchaseStatus.pending:
          setState(() => _isProcessing = true);
          AppDialogs.showToastModal(
            context,
            message: context.tr('play_purchase_pending'),
            icon: Icons.hourglass_top_rounded,
            iconColor: Colors.orange,
          );
          break;

        case PurchaseStatus.canceled:
          if (purchase.pendingCompletePurchase) {
            await _billingClient.completePurchase(purchase);
          }
          if (!mounted) return;
          setState(() {
            _isProcessing = false;
            _pendingPlanId = null;
            _restoreRequested = false;
          });
          AppDialogs.showToastModal(
            context,
            message: context.tr('play_purchase_cancelled'),
            icon: Icons.cancel_outlined,
            iconColor: Colors.orange,
          );
          break;

        case PurchaseStatus.error:
          if (purchase.pendingCompletePurchase) {
            await _billingClient.completePurchase(purchase);
          }
          if (!mounted) return;
          setState(() {
            _isProcessing = false;
            _pendingPlanId = null;
            _restoreRequested = false;
          });
          AppDialogs.showToastModal(
            context,
            message: purchase.error?.message.isNotEmpty == true
                ? purchase.error!.message
                : context.tr('payment_not_completed'),
            icon: Icons.error_outline_rounded,
            iconColor: Colors.redAccent,
          );
          break;

        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          await _verifyAndCompletePlayPurchase(purchase);
          break;
      }
    }
  }

  Future<void> _verifyAndCompletePlayPurchase(PurchaseDetails purchase) async {
    final planId = _resolvePlanIdForPurchase(purchase);
    if (planId == null) {
      if (!mounted) return;
      setState(() {
        _isProcessing = false;
        _pendingPlanId = null;
        _restoreRequested = false;
      });
      AppDialogs.showToastModal(
        context,
        message: context.tr('play_product_not_configured'),
        icon: Icons.error_outline_rounded,
        iconColor: Colors.redAccent,
      );
      return;
    }

    if (mounted) {
      setState(() => _isProcessing = true);
    }

    final verifyRes = await SubscriptionService.verifyGooglePlayPurchase(
      planId: planId,
      productId: purchase.productID,
      purchaseToken: purchase.verificationData.serverVerificationData,
      orderId: purchase.purchaseID,
    );

    if (verifyRes.success && purchase.pendingCompletePurchase) {
      try {
        await _billingClient.completePurchase(purchase);
      } catch (_) {}
    }

    if (!mounted) return;
    setState(() {
      _isProcessing = false;
      _pendingPlanId = null;
      _restoreRequested = false;
    });

    await _loadOverview();
    if (!mounted) return;

    if (verifyRes.success) {
      AppDialogs.showSuccessModal(
        context,
        title: context.tr('subscription_activated'),
        message: verifyRes.message.isNotEmpty
            ? verifyRes.message
            : context.tr('play_purchase_verified'),
      );
    } else {
      AppDialogs.showToastModal(
        context,
        message: verifyRes.message.isNotEmpty
            ? verifyRes.message
            : context.tr('payment_not_completed'),
        icon: Icons.error_outline_rounded,
        iconColor: Colors.redAccent,
      );
    }
  }

  int? _resolvePlanIdForPurchase(PurchaseDetails purchase) {
    if (_pendingPlanId != null) return _pendingPlanId;
    final plans = _overview?.plans ?? const <SubscriptionPlanItem>[];
    for (final plan in plans) {
      if (plan.googlePlayProductId?.trim() == purchase.productID.trim()) {
        return plan.id;
      }
    }
    return null;
  }

  Future<void> _handleRestorePurchases() async {
    if (_isProcessing) return;
    final available = await _billingClient.isAvailable();
    if (!mounted) return;
    if (!available) {
      AppDialogs.showToastModal(
        context,
        message: context.tr('play_store_unavailable'),
        icon: Icons.error_outline_rounded,
        iconColor: Colors.redAccent,
      );
      return;
    }

    setState(() {
      _isProcessing = true;
      _restoreRequested = true;
    });

    try {
      final user = AuthService.getStoredUser();
      await _billingClient.restorePurchases(
        applicationUserName: user != null ? '${user.id}' : null,
      );
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isProcessing = false;
        _restoreRequested = false;
      });
      AppDialogs.showToastModal(
        context,
        message: context.tr('no_restorable_purchases'),
        icon: Icons.info_outline_rounded,
        iconColor: Colors.orange,
      );
    }
  }

  Future<void> _handleSelectPlan(SubscriptionPlanItem plan) async {
    if (!plan.canSelect || _isProcessing) return;

    if (plan.isFree) {
      setState(() => _isProcessing = true);
      final res = await SubscriptionService.subscribeFree(plan.id);
      if (!mounted) return;
      setState(() => _isProcessing = false);
      await _loadOverview();
      if (!mounted) return;
      if (res.success) {
        AppDialogs.showSuccessModal(
          context,
          title: context.tr('subscription_activated'),
          message: res.message,
        );
      } else {
        AppDialogs.showToastModal(
          context,
          message: res.message,
          icon: Icons.error_outline_rounded,
          iconColor: Colors.redAccent,
        );
      }
      return;
    }

    final productId = plan.googlePlayProductId?.trim() ?? '';
    if (productId.isEmpty) {
      AppDialogs.showToastModal(
        context,
        message: context.tr('play_product_not_configured'),
        icon: Icons.error_outline_rounded,
        iconColor: Colors.redAccent,
      );
      return;
    }

    final available = await _billingClient.isAvailable();
    if (!mounted) return;
    if (!available) {
      AppDialogs.showToastModal(
        context,
        message: context.tr('play_store_unavailable'),
        icon: Icons.error_outline_rounded,
        iconColor: Colors.redAccent,
      );
      return;
    }

    setState(() {
      _isProcessing = true;
      _pendingPlanId = plan.id;
    });

    ProductDetails? storeProduct = PlayBillingService.resolveProductForPlan(_storeProducts, plan);
    if (storeProduct == null) {
      try {
        final response = await _billingClient.queryProductDetails({productId});
        if (!mounted) return;
        if (response.productDetails.isNotEmpty) {
          _storeProducts = {
            ..._storeProducts,
            ...response.productDetails,
          }.toList();
          storeProduct = PlayBillingService.resolveProductForPlan(_storeProducts, plan);
        }
      } catch (_) {}
    }

    if (storeProduct == null) {
      if (!mounted) return;
      setState(() {
        _isProcessing = false;
        _pendingPlanId = null;
      });
      AppDialogs.showToastModal(
        context,
        message: context.tr('play_product_not_found'),
        icon: Icons.error_outline_rounded,
        iconColor: Colors.redAccent,
      );
      return;
    }

    final user = AuthService.getStoredUser();
    final purchaseParam = PlayBillingService.buildPurchaseParam(
      productDetails: storeProduct,
      applicationUserName: user != null ? '${user.id}' : null,
    );

    try {
      final launched = (!plan.isRecurring && plan.expiryDays > 0)
          ? await _billingClient.buyConsumable(purchaseParam: purchaseParam, autoConsume: true)
          : await _billingClient.buyNonConsumable(purchaseParam: purchaseParam);

      if (!launched && mounted) {
        setState(() {
          _isProcessing = false;
          _pendingPlanId = null;
        });
        AppDialogs.showToastModal(
          context,
          message: context.tr('payment_not_completed'),
          icon: Icons.error_outline_rounded,
          iconColor: Colors.redAccent,
        );
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isProcessing = false;
        _pendingPlanId = null;
      });
      AppDialogs.showToastModal(
        context,
        message: context.tr('payment_not_completed'),
        icon: Icons.error_outline_rounded,
        iconColor: Colors.redAccent,
      );
    }
  }

  Future<void> _showHistorySheet() async {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.surface(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) => FutureBuilder<SubscriptionHistoryData?>(
        future: SubscriptionService.fetchHistory(),
        builder: (ctx, snapshot) {
          return SafeArea(
            child: SizedBox(
              height: MediaQuery.of(ctx).size.height * 0.72,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: AppTheme.border(ctx),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      context.tr('subscription_history'),
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textPrimary(ctx),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Expanded(
                      child: snapshot.connectionState == ConnectionState.waiting
                          ? Center(child: CircularProgressIndicator(color: AppTheme.primary(ctx)))
                          : (!snapshot.hasData ||
                                  (snapshot.data!.subscriptions.isEmpty &&
                                      snapshot.data!.transactions.isEmpty))
                              ? Center(
                                  child: Text(
                                    ctx.tr('no_sub_payment_history'),
                                    style: TextStyle(color: AppTheme.textSecondary(ctx)),
                                  ),
                                )
                              : ListView(
                                  children: [
                                    if (snapshot.data!.subscriptions.isNotEmpty) ...[
                                      Text(
                                        ctx.tr('plans'),
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.bold,
                                          color: AppTheme.textSecondary(ctx),
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      ...snapshot.data!.subscriptions.map((sub) => Container(
                                            margin: const EdgeInsets.only(bottom: 8),
                                            padding: const EdgeInsets.all(12),
                                            decoration: BoxDecoration(
                                              color: AppTheme.background(ctx),
                                              borderRadius: BorderRadius.circular(14),
                                              border: Border.all(color: AppTheme.border(ctx)),
                                            ),
                                            child: Row(
                                              children: [
                                                Expanded(
                                                  child: Column(
                                                    crossAxisAlignment: CrossAxisAlignment.start,
                                                    children: [
                                                      Text(
                                                        sub.trPlanTitle,
                                                        style: TextStyle(
                                                          fontWeight: FontWeight.bold,
                                                          color: AppTheme.textPrimary(ctx),
                                                        ),
                                                      ),
                                                      const SizedBox(height: 2),
                                                      Text(
                                                        '${sub.trStartsAtHuman} • ${sub.trExpiresAtHuman}',
                                                        style: TextStyle(
                                                          fontSize: 11.5,
                                                          color: AppTheme.textSecondary(ctx),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                                Container(
                                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                                  decoration: BoxDecoration(
                                                    color: sub.status == 'active'
                                                        ? const Color(0xFFDCFCE7)
                                                        : AppTheme.border(ctx).withValues(alpha: 0.35),
                                                    borderRadius: BorderRadius.circular(10),
                                                  ),
                                                  child: Text(
                                                    sub.trStatus,
                                                    style: TextStyle(
                                                      fontSize: 10,
                                                      fontWeight: FontWeight.bold,
                                                      color: sub.status == 'active'
                                                          ? const Color(0xFF166534)
                                                          : AppTheme.textSecondary(ctx),
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          )),
                                      const SizedBox(height: 14),
                                    ],
                                    if (snapshot.data!.transactions.isNotEmpty) ...[
                                      Text(
                                        ctx.tr('payments'),
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.bold,
                                          color: AppTheme.textSecondary(ctx),
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      ...snapshot.data!.transactions.map((tx) => Container(
                                            margin: const EdgeInsets.only(bottom: 8),
                                            padding: const EdgeInsets.all(12),
                                            decoration: BoxDecoration(
                                              color: AppTheme.background(ctx),
                                              borderRadius: BorderRadius.circular(14),
                                              border: Border.all(color: AppTheme.border(ctx)),
                                            ),
                                            child: Row(
                                              children: [
                                                Expanded(
                                                  child: Column(
                                                    crossAxisAlignment: CrossAxisAlignment.start,
                                                    children: [
                                                      Text(
                                                        ctx.trParams('plan_payment_amount', {
                                                          'plan': tx.trPlanTitle,
                                                          'amount': tx.amount.toStringAsFixed(2),
                                                        }),
                                                        style: TextStyle(
                                                          fontWeight: FontWeight.bold,
                                                          color: AppTheme.textPrimary(ctx),
                                                        ),
                                                      ),
                                                      const SizedBox(height: 2),
                                                      Text(
                                                        '${tx.googlePlayOrderId ?? tx.razorpayPaymentId ?? tx.razorpayOrderId ?? '#${tx.id}'} • ${tx.billingProvider == 'google_play' ? 'Google Play' : 'Razorpay'} • ${tx.trCreatedAtHuman}',
                                                        style: TextStyle(
                                                          fontSize: 11,
                                                          color: AppTheme.textSecondary(ctx),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                                Text(
                                                  tx.trStatus,
                                                  style: TextStyle(
                                                    fontSize: 10.5,
                                                    fontWeight: FontWeight.bold,
                                                    color: tx.status == 'successful'
                                                        ? const Color(0xFF16A34A)
                                                        : (tx.status == 'failed' ? Colors.redAccent : Colors.orange),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          )),
                                    ],
                                  ],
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

  @override
  Widget build(BuildContext context) {
    final primaryDark = AppTheme.primary(context);
    final isDark = AppTheme.isDark(context);

    if (!AuthService.isLoggedIn()) {
      return Scaffold(
        backgroundColor: AppTheme.background(context),
        appBar: AppBar(
          title: Text(context.tr('subscriptions')),
          backgroundColor: primaryDark,
          foregroundColor: Colors.white,
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.workspace_premium_rounded, size: 56, color: primaryDark),
                const SizedBox(height: 16),
                Text(
                  context.tr('sign_in_required'),
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textPrimary(context),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  context.tr('subscriptions_desc'),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppTheme.textSecondary(context)),
                ),
                const SizedBox(height: 20),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: primaryDark),
                  onPressed: () async {
                    final ok = await Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const LoginScreen()),
                    );
                    if (ok == true) _loadOverview();
                  },
                  child: Text(context.tr('login'), style: const TextStyle(color: Colors.white)),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppTheme.background(context),
      appBar: AppBar(
        backgroundColor: isDark ? const Color(0xFF042F2E) : const Color(0xFF064E3B),
        foregroundColor: Colors.white,
        elevation: 0,
        title: Text(
          context.tr('subscriptions'),
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            tooltip: context.tr('restore_purchases'),
            icon: const Icon(Icons.restore_rounded),
            onPressed: _handleRestorePurchases,
          ),
          IconButton(
            tooltip: context.tr('subscription_history'),
            icon: const Icon(Icons.history_rounded),
            onPressed: _showHistorySheet,
          ),
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _loadOverview,
          ),
        ],
      ),
      body: Stack(
        children: [
          _isLoading
              ? Center(child: CircularProgressIndicator(color: primaryDark))
              : _overview == null
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            context.tr('unable_load_sub_plans'),
                            style: TextStyle(color: AppTheme.textSecondary(context)),
                          ),
                          const SizedBox(height: 12),
                          ElevatedButton(
                            onPressed: _loadOverview,
                            child: Text(context.tr('retry')),
                          ),
                        ],
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: _loadOverview,
                      color: primaryDark,
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                        children: [
                          _buildCurrentPlanBanner(context, _overview!),
                          const SizedBox(height: 16),
                          if (_overview!.usage.isNotEmpty) ...[
                            _buildUsageCard(context, _overview!),
                            const SizedBox(height: 20),
                          ],
                          Text(
                            context.trParams('account_type_plans', {
                              'role': _overview!.trAccountTypeLabel,
                            }),
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.textPrimary(context),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            context.tr('subscribe_upgrade_unlock_desc'),
                            style: TextStyle(
                              fontSize: 12.5,
                              color: AppTheme.textSecondary(context),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: primaryDark.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: primaryDark.withValues(alpha: 0.2)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.verified_user_rounded, size: 14, color: primaryDark),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    context.tr('google_play_secure_billing'),
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: primaryDark,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          if (_overview!.plans.isEmpty)
                            Container(
                              padding: const EdgeInsets.all(24),
                              decoration: BoxDecoration(
                                color: AppTheme.surface(context),
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(color: AppTheme.border(context)),
                              ),
                              child: Text(
                                context.tr('no_plans_published_desc'),
                                textAlign: TextAlign.center,
                                style: TextStyle(color: AppTheme.textSecondary(context)),
                              ),
                            )
                          else
                            ..._overview!.plans.map((p) => _buildPlanCard(context, p)),
                        ],
                      ),
                    ),
          if (_isProcessing)
            Container(
              color: Colors.black.withValues(alpha: 0.35),
              child: Center(
                child: CircularProgressIndicator(color: primaryDark),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildCurrentPlanBanner(BuildContext context, SubscriptionOverview overview) {
    final active = overview.activeSubscription;
    final isDark = AppTheme.isDark(context);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: active != null
              ? (isDark
                  ? [const Color(0xFF042F2E), const Color(0xFF0F172A)]
                  : [const Color(0xFF064E3B), const Color(0xFF0D9488)])
              : [const Color(0xFF991B1B), const Color(0xFFDC2626)],
        ),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.workspace_premium_rounded, color: Colors.white, size: 22),
              const SizedBox(width: 8),
              Text(
                active != null ? context.tr('current_plan') : context.tr('no_active_plan'),
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: Colors.white70,
                  letterSpacing: 0.6,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            active?.trTitle ?? context.tr('no_active_subscription'),
            style: const TextStyle(
              fontSize: 21,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 10),
          if (active != null)
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                _bannerPill(Icons.schedule_rounded, active.trExpiryLabel),
                if (active.isRecurring)
                  _bannerPill(Icons.autorenew_rounded, active.trBillingCycleLabel),
                if (active.autoRenew)
                  _bannerPill(Icons.verified_outlined, context.tr('auto_renews_badge')),
                _bannerPill(
                  active.adsEnabled ? Icons.campaign_outlined : Icons.auto_awesome_rounded,
                  active.trAdsLabel,
                ),
              ],
            )
          else
            Text(
              context.tr('choose_plan_below_desc'),
              style: const TextStyle(fontSize: 12.5, color: Colors.white70),
            ),
        ],
      ),
    );
  }

  Widget _bannerPill(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: Colors.white),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: Colors.white),
          ),
        ],
      ),
    );
  }

  Widget _buildUsageCard(BuildContext context, SubscriptionOverview overview) {
    final primaryDark = AppTheme.primary(context);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surface(context),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.border(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.tr('your_card_business_usage'),
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: AppTheme.textPrimary(context),
            ),
          ),
          const SizedBox(height: 12),
          ...overview.usage.map((u) {
            final ratio = u.isUnlimited
                ? 0.15
                : (u.limit > 0 ? (u.used / u.limit).clamp(0.0, 1.0) : 1.0);
            final atCap = u.isAtLimit;

            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        u.trLabel,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.textPrimary(context),
                        ),
                      ),
                      Text(
                        '${u.used} / ${!u.hasSubscription ? '0' : (u.isUnlimited ? context.tr('unlimited') : '${u.limit}')}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: u.isUnlimited
                              ? primaryDark
                              : (atCap ? const Color(0xFFD97706) : AppTheme.textPrimary(context)),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: ratio,
                      minHeight: 6,
                      backgroundColor: AppTheme.border(context).withValues(alpha: 0.4),
                      valueColor: AlwaysStoppedAnimation<Color>(
                        u.isUnlimited
                            ? primaryDark
                            : (atCap ? const Color(0xFFF59E0B) : primaryDark),
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildPlanCard(BuildContext context, SubscriptionPlanItem plan) {
    final primaryDark = AppTheme.primary(context);
    final storeProduct = !plan.isFree
        ? PlayBillingService.resolveProductForPlan(_storeProducts, plan)
        : null;
    final displayPrice = storeProduct?.price ?? plan.trFormattedAmount;
    final cycleText = plan.isRecurring ? plan.trBillingCycleLabel : plan.trExpiryLabel;

    String ctaLabel;
    if (plan.actionState == 'current') {
      ctaLabel = context.tr('current_active_plan_btn');
    } else if (!plan.canSelect) {
      ctaLabel = plan.actionState == 'downgrade_blocked'
          ? context.tr('higher_plan_active')
          : context.tr('unavailable');
    } else if (plan.isFree) {
      ctaLabel = plan.actionState == 'renew'
          ? context.tr('renew_free_plan')
          : context.tr('activate_free_plan');
    } else if (plan.actionState == 'upgrade') {
      ctaLabel = context.trParams('upgrade_for_amount', {'amount': displayPrice});
    } else if (plan.actionState == 'renew') {
      ctaLabel = context.trParams('renew_for_amount', {'amount': displayPrice});
    } else {
      ctaLabel = context.trParams('subscribe_for_amount', {'amount': displayPrice});
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppTheme.surface(context),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: plan.isFeatured || plan.isCurrent ? primaryDark : AppTheme.border(context),
          width: plan.isFeatured || plan.isCurrent ? 1.8 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  plan.trTitle,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textPrimary(context),
                  ),
                ),
              ),
              if (plan.trBadgeText != null && plan.trBadgeText!.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: primaryDark.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    plan.trBadgeText!,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.bold,
                      color: primaryDark,
                    ),
                  ),
                ),
            ],
          ),
          if (plan.trDescription.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              plan.trDescription,
              style: TextStyle(fontSize: 12.5, color: AppTheme.textSecondary(context)),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                displayPrice,
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w900,
                  color: AppTheme.textPrimary(context),
                ),
              ),
              const SizedBox(width: 6),
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  '/ $cycleText',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textSecondary(context),
                  ),
                ),
              ),
              const Spacer(),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (!plan.isFree)
                    Container(
                      margin: const EdgeInsets.only(bottom: 4),
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: plan.isRecurring
                            ? const Color(0xFFE0E7FF)
                            : AppTheme.background(context),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: plan.isRecurring
                              ? const Color(0xFF818CF8)
                              : AppTheme.border(context),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            plan.isRecurring
                                ? Icons.autorenew_rounded
                                : Icons.bolt_rounded,
                            size: 11,
                            color: plan.isRecurring
                                ? const Color(0xFF4338CA)
                                : AppTheme.textSecondary(context),
                          ),
                          const SizedBox(width: 3),
                          Text(
                            context.tr(
                              plan.isRecurring
                                  ? 'billing_recurring_label'
                                  : 'billing_one_time_label',
                            ),
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: plan.isRecurring
                                  ? const Color(0xFF4338CA)
                                  : AppTheme.textSecondary(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: plan.adsEnabled
                          ? const Color(0xFFFEF3C7)
                          : const Color(0xFFDCFCE7),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      plan.trAdsLabel,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: plan.adsEnabled
                            ? const Color(0xFF92400E)
                            : const Color(0xFF166534),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (!plan.isFree && plan.isRecurring) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                Icon(Icons.autorenew_rounded, size: 13, color: primaryDark),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    context.tr('renews_automatically_note'),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: AppTheme.textSecondary(context),
                    ),
                  ),
                ),
              ],
            ),
          ],
          if (plan.roleLimits.isNotEmpty) ...[
            const SizedBox(height: 14),
            Divider(height: 1, color: AppTheme.divider(context)),
            const SizedBox(height: 10),
            ...plan.roleLimits.map((rl) => Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        rl.trLabel,
                        style: TextStyle(fontSize: 12.5, color: AppTheme.textSecondary(context)),
                      ),
                      Text(
                        rl.isUnlimited
                            ? context.tr('unlimited')
                            : context.trParams('max_limit_count', {'limit': '${rl.limit}'}),
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.bold,
                          color: rl.isUnlimited ? primaryDark : AppTheme.textPrimary(context),
                        ),
                      ),
                    ],
                  ),
                )),
          ],
          if (plan.trFeatures.isNotEmpty) ...[
            const SizedBox(height: 8),
            ...plan.trFeatures.map((f) => Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    children: [
                      Icon(Icons.check_circle_rounded, size: 15, color: primaryDark),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          f,
                          style: TextStyle(fontSize: 12, color: AppTheme.textPrimary(context)),
                        ),
                      ),
                    ],
                  ),
                )),
          ],
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            height: 44,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: plan.canSelect
                    ? primaryDark
                    : (plan.isCurrent ? const Color(0xFFDCFCE7) : AppTheme.border(context)),
                foregroundColor: plan.canSelect
                    ? Colors.white
                    : (plan.isCurrent ? const Color(0xFF166534) : AppTheme.textSecondary(context)),
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              onPressed: plan.canSelect ? () => _handleSelectPlan(plan) : null,
              child: Text(
                ctaLabel,
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
