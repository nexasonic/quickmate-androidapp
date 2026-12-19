import '../core/app_language.dart';

class ActiveSubscriptionInfo {
  final int id;
  final int? planId;
  final String title;
  final double amountPaid;
  final String currency;
  final int expiryDays;
  final bool isLifetime;
  final String expiryLabel;
  final String? startsAt;
  final String? expiresAt;
  final int? remainingDays;
  final String status;
  final bool adsEnabled;
  final int adsIntervalMinutes;
  final String adsLabel;
  final String billingType;
  final bool isRecurring;
  final bool autoRenew;
  final String billingProvider;
  final String billingCycleLabel;
  final Map<String, int> limits;

  ActiveSubscriptionInfo({
    required this.id,
    this.planId,
    required this.title,
    this.amountPaid = 0,
    this.currency = 'INR',
    this.expiryDays = 0,
    this.isLifetime = true,
    this.expiryLabel = 'No Expiry',
    this.startsAt,
    this.expiresAt,
    this.remainingDays,
    this.status = 'active',
    this.adsEnabled = false,
    this.adsIntervalMinutes = 0,
    this.adsLabel = 'Ad-Free',
    this.billingType = 'one_time',
    this.isRecurring = false,
    this.autoRenew = false,
    this.billingProvider = 'razorpay',
    this.billingCycleLabel = 'One-time',
    this.limits = const {},
  });

  String get trTitle => AppLanguage.translateSubscriptionTitle(title);
  String get trExpiryLabel => AppLanguage.translateExpiryLabel(expiryLabel);
  String get trAdsLabel => AppLanguage.translateAdsLabel(adsLabel);
  String get trBillingCycleLabel => AppLanguage.translateBillingCycleLabel(billingCycleLabel, isRecurring: isRecurring);

  factory ActiveSubscriptionInfo.fromJson(Map<String, dynamic> json) {
    final rawLimits = json['limits'] as Map<String, dynamic>? ?? {};
    final parsedLimits = <String, int>{};
    rawLimits.forEach((k, v) {
      if (v is num) parsedLimits[k] = v.toInt();
    });

    return ActiveSubscriptionInfo(
      id: (json['id'] as num?)?.toInt() ?? 0,
      planId: (json['plan_id'] as num?)?.toInt(),
      title: json['title']?.toString() ?? 'Subscription',
      amountPaid: (json['amount_paid'] as num?)?.toDouble() ?? 0.0,
      currency: json['currency']?.toString() ?? 'INR',
      expiryDays: (json['expiry_days'] as num?)?.toInt() ?? 0,
      isLifetime: json['is_lifetime'] == true || json['expiry_days'] == 0,
      expiryLabel: json['expiry_label']?.toString() ?? 'No Expiry',
      startsAt: json['starts_at']?.toString(),
      expiresAt: json['expires_at']?.toString(),
      remainingDays: (json['remaining_days'] as num?)?.toInt(),
      status: json['status']?.toString() ?? 'active',
      adsEnabled: json['ads_enabled'] == true || json['ads_enabled'] == 1,
      adsIntervalMinutes: (json['ads_interval_minutes'] as num?)?.toInt() ?? 0,
      adsLabel: json['ads_label']?.toString() ?? 'Ad-Free',
      billingType: json['billing_type']?.toString() ?? 'one_time',
      isRecurring: json['is_recurring'] == true || json['is_recurring'] == 1 || json['billing_type']?.toString() == 'recurring',
      autoRenew: json['auto_renew'] == true || json['auto_renew'] == 1,
      billingProvider: json['billing_provider']?.toString() ?? 'razorpay',
      billingCycleLabel: json['billing_cycle_label']?.toString() ??
          ((json['is_recurring'] == true || json['billing_type']?.toString() == 'recurring') ? 'Recurring' : 'One-time'),
      limits: parsedLimits,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      if (planId != null) 'plan_id': planId,
      'title': title,
      'amount_paid': amountPaid,
      'currency': currency,
      'expiry_days': expiryDays,
      'is_lifetime': isLifetime,
      'expiry_label': expiryLabel,
      if (startsAt != null) 'starts_at': startsAt,
      if (expiresAt != null) 'expires_at': expiresAt,
      if (remainingDays != null) 'remaining_days': remainingDays,
      'status': status,
      'ads_enabled': adsEnabled,
      'ads_interval_minutes': adsIntervalMinutes,
      'ads_label': adsLabel,
      'billing_type': billingType,
      'is_recurring': isRecurring,
      'auto_renew': autoRenew,
      'billing_provider': billingProvider,
      'billing_cycle_label': billingCycleLabel,
      'limits': limits,
    };
  }
}

class SubscriptionUsageItem {
  final String key;
  final String label;
  final String singular;
  final int used;
  final int limit;
  final bool isUnlimited;
  final int? remaining;
  final bool canCreate;
  final bool hasSubscription;

  String get trLabel => AppLanguage.translateUsageLabel(key, fallbackLabel: label);

  SubscriptionUsageItem({
    required this.key,
    required this.label,
    required this.singular,
    required this.used,
    required this.limit,
    required this.isUnlimited,
    this.remaining,
    required this.canCreate,
    required this.hasSubscription,
  });

  bool get isOverLimit =>
      hasSubscription && !isUnlimited && limit > 0 && used > limit;

  bool get isAtLimit =>
      !hasSubscription || (!isUnlimited && limit > 0 && used >= limit);

  factory SubscriptionUsageItem.fromJson(Map<String, dynamic> json) {
    return SubscriptionUsageItem(
      key: json['key']?.toString() ?? '',
      label: json['label']?.toString() ?? '',
      singular: json['singular']?.toString() ?? 'Card',
      used: (json['used'] as num?)?.toInt() ?? 0,
      limit: (json['limit'] as num?)?.toInt() ?? 0,
      isUnlimited: json['is_unlimited'] == true,
      remaining: (json['remaining'] as num?)?.toInt(),
      canCreate: json['can_create'] == true,
      hasSubscription: json['has_subscription'] == true,
    );
  }
}

class PlanRoleLimitItem {
  final String key;
  final String label;
  final int limit;
  final bool isUnlimited;

  PlanRoleLimitItem({
    required this.key,
    required this.label,
    required this.limit,
    required this.isUnlimited,
  });

  String get trLabel => AppLanguage.translateUsageLabel(key, fallbackLabel: label);

  factory PlanRoleLimitItem.fromJson(Map<String, dynamic> json) {
    return PlanRoleLimitItem(
      key: json['key']?.toString() ?? '',
      label: json['label']?.toString() ?? '',
      limit: (json['limit'] as num?)?.toInt() ?? 0,
      isUnlimited: json['is_unlimited'] == true || (json['limit'] as num?)?.toInt() == 0,
    );
  }
}

class SubscriptionPlanItem {
  final int id;
  final String title;
  final String slug;
  final String description;
  final String? badgeText;
  final List<String> features;
  final double amount;
  final String formattedAmount;
  final String currency;
  final bool isFree;
  final int expiryDays;
  final String expiryLabel;
  final List<PlanRoleLimitItem> roleLimits;
  final bool adsEnabled;
  final int adsIntervalMinutes;
  final String adsLabel;
  final String billingType;
  final bool isRecurring;
  final String recurringInterval;
  final int recurringIntervalCount;
  final String billingCycleLabel;
  final String? googlePlayProductId;
  final String? googlePlayBasePlanId;
  final bool isFeatured;
  final bool isDefault;
  final bool isCurrent;
  final bool canSelect;
  final String actionState;
  final String? actionReason;

  SubscriptionPlanItem({
    required this.id,
    required this.title,
    required this.slug,
    required this.description,
    this.badgeText,
    this.features = const [],
    required this.amount,
    required this.formattedAmount,
    this.currency = 'INR',
    required this.isFree,
    required this.expiryDays,
    required this.expiryLabel,
    this.roleLimits = const [],
    this.adsEnabled = false,
    this.adsIntervalMinutes = 0,
    this.adsLabel = 'Ad-Free',
    this.billingType = 'one_time',
    this.isRecurring = false,
    this.recurringInterval = 'month',
    this.recurringIntervalCount = 1,
    this.billingCycleLabel = 'One-time',
    this.googlePlayProductId,
    this.googlePlayBasePlanId,
    this.isFeatured = false,
    this.isDefault = false,
    this.isCurrent = false,
    this.canSelect = true,
    this.actionState = 'subscribe',
    this.actionReason,
  });

  String get trTitle => AppLanguage.translateSubscriptionTitle(title);
  String get trDescription => AppLanguage.translateSubscriptionDesc(description);
  String? get trBadgeText => badgeText != null ? AppLanguage.translateBadgeText(badgeText) : null;
  List<String> get trFeatures => features.map(AppLanguage.translateSubscriptionFeature).toList();
  String get trFormattedAmount => AppLanguage.translateAmountLabel(formattedAmount);
  String get trExpiryLabel => AppLanguage.translateExpiryLabel(expiryLabel);
  String get trAdsLabel => AppLanguage.translateAdsLabel(adsLabel);
  String get trBillingCycleLabel => AppLanguage.translateBillingCycleLabel(billingCycleLabel, isRecurring: isRecurring);

  factory SubscriptionPlanItem.fromJson(Map<String, dynamic> json) {
    final rawFeatures = json['features'] as List? ?? [];
    final rawRoleLimits = json['role_limits'] as List? ?? [];

    return SubscriptionPlanItem(
      id: (json['id'] as num?)?.toInt() ?? 0,
      title: json['title']?.toString() ?? '',
      slug: json['slug']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      badgeText: json['badge_text']?.toString(),
      features: rawFeatures.map((e) => e.toString()).toList(),
      amount: (json['amount'] as num?)?.toDouble() ?? 0.0,
      formattedAmount: json['formatted_amount']?.toString() ?? 'Free',
      currency: json['currency']?.toString() ?? 'INR',
      isFree: json['is_free'] == true || ((json['amount'] as num?)?.toDouble() ?? 0) <= 0,
      expiryDays: (json['expiry_days'] as num?)?.toInt() ?? 0,
      expiryLabel: json['expiry_label']?.toString() ?? 'No Expiry',
      roleLimits: rawRoleLimits
          .whereType<Map<String, dynamic>>()
          .map(PlanRoleLimitItem.fromJson)
          .toList(),
      adsEnabled: json['ads_enabled'] == true || json['ads_enabled'] == 1,
      adsIntervalMinutes: (json['ads_interval_minutes'] as num?)?.toInt() ?? 0,
      adsLabel: json['ads_label']?.toString() ?? 'Ad-Free',
      billingType: json['billing_type']?.toString() ?? 'one_time',
      isRecurring: json['is_recurring'] == true || json['is_recurring'] == 1 || json['billing_type']?.toString() == 'recurring',
      recurringInterval: json['recurring_interval']?.toString() ?? 'month',
      recurringIntervalCount: (json['recurring_interval_count'] as num?)?.toInt() ?? 1,
      billingCycleLabel: json['billing_cycle_label']?.toString() ??
          ((json['is_recurring'] == true || json['billing_type']?.toString() == 'recurring') ? 'Recurring' : 'One-time'),
      googlePlayProductId: _nonEmpty(json['google_play_product_id']),
      googlePlayBasePlanId: _nonEmpty(json['google_play_base_plan_id']),
      isFeatured: json['is_featured'] == true,
      isDefault: json['is_default'] == true,
      isCurrent: json['is_current'] == true,
      canSelect: json['can_select'] == true,
      actionState: json['action_state']?.toString() ?? 'subscribe',
      actionReason: json['action_reason']?.toString(),
    );
  }
}

class SubscriptionOverview {
  final ActiveSubscriptionInfo? activeSubscription;
  final List<SubscriptionUsageItem> usage;
  final Map<String, SubscriptionUsageItem> usageMap;
  final List<SubscriptionPlanItem> plans;
  final String razorpayKeyId;
  final String contactPhone;
  final String accountType;
  final String accountTypeLabel;

  SubscriptionOverview({
    this.activeSubscription,
    this.usage = const [],
    this.usageMap = const {},
    this.plans = const [],
    this.razorpayKeyId = '',
    this.contactPhone = '',
    this.accountType = 'normal',
    this.accountTypeLabel = 'Client / User',
  });

  String get trAccountTypeLabel =>
      AppLanguage.translateAccountType(accountType, fallbackLabel: accountTypeLabel);

  factory SubscriptionOverview.fromJson(Map<String, dynamic> json) {
    final rawSub = json['active_subscription'];
    final rawUsage = json['usage'] as List? ?? [];
    final rawPlans = json['plans'] as List? ?? [];

    final parsedUsage = rawUsage
        .whereType<Map<String, dynamic>>()
        .map(SubscriptionUsageItem.fromJson)
        .toList();

    final map = <String, SubscriptionUsageItem>{
      for (final u in parsedUsage) u.key: u,
    };

    return SubscriptionOverview(
      activeSubscription: rawSub is Map<String, dynamic>
          ? ActiveSubscriptionInfo.fromJson(rawSub)
          : null,
      usage: parsedUsage,
      usageMap: map,
      plans: rawPlans
          .whereType<Map<String, dynamic>>()
          .map(SubscriptionPlanItem.fromJson)
          .toList(),
      razorpayKeyId: json['razorpay_key_id']?.toString() ?? '',
      contactPhone: json['contact_phone']?.toString() ?? '',
      accountType: json['account_type']?.toString() ?? 'normal',
      accountTypeLabel: json['account_type_label']?.toString() ?? 'Client / User',
    );
  }
}

class SubscriptionHistoryItem {
  final int id;
  final String planTitle;
  final double amountPaid;
  final String expiryLabel;
  final String status;
  final bool adsEnabled;
  final int adsIntervalMinutes;
  final String startsAtHuman;
  final String expiresAtHuman;
  final String billingType;
  final bool isRecurring;
  final bool autoRenew;
  final String billingProvider;
  final String billingCycleLabel;

  SubscriptionHistoryItem({
    required this.id,
    required this.planTitle,
    required this.amountPaid,
    required this.expiryLabel,
    required this.status,
    required this.adsEnabled,
    required this.adsIntervalMinutes,
    required this.startsAtHuman,
    required this.expiresAtHuman,
    this.billingType = 'one_time',
    this.isRecurring = false,
    this.autoRenew = false,
    this.billingProvider = 'razorpay',
    this.billingCycleLabel = 'One-time',
  });

  String get trPlanTitle => AppLanguage.translateSubscriptionTitle(planTitle);
  String get trExpiryLabel => AppLanguage.translateExpiryLabel(expiryLabel);
  String get trStatus => AppLanguage.translateSubStatus(status);
  String get trStartsAtHuman => AppLanguage.translateHumanTime(startsAtHuman);
  String get trExpiresAtHuman => AppLanguage.translateHumanTime(expiresAtHuman);
  String get trBillingCycleLabel => AppLanguage.translateBillingCycleLabel(billingCycleLabel, isRecurring: isRecurring);

  factory SubscriptionHistoryItem.fromJson(Map<String, dynamic> json) {
    return SubscriptionHistoryItem(
      id: (json['id'] as num?)?.toInt() ?? 0,
      planTitle: json['plan_title']?.toString() ?? 'Subscription',
      amountPaid: (json['amount_paid'] as num?)?.toDouble() ?? 0.0,
      expiryLabel: json['expiry_label']?.toString() ?? 'No Expiry',
      status: json['status']?.toString() ?? 'active',
      adsEnabled: json['ads_enabled'] == true,
      adsIntervalMinutes: (json['ads_interval_minutes'] as num?)?.toInt() ?? 0,
      startsAtHuman: json['starts_at_human']?.toString() ?? '',
      expiresAtHuman: json['expires_at_human']?.toString() ?? 'No Expiry',
      billingType: json['billing_type']?.toString() ?? 'one_time',
      isRecurring: json['is_recurring'] == true || json['is_recurring'] == 1 || json['billing_type']?.toString() == 'recurring',
      autoRenew: json['auto_renew'] == true || json['auto_renew'] == 1,
      billingProvider: json['billing_provider']?.toString() ?? 'razorpay',
      billingCycleLabel: json['billing_cycle_label']?.toString() ??
          ((json['is_recurring'] == true || json['billing_type']?.toString() == 'recurring') ? 'Recurring' : 'One-time'),
    );
  }
}

class SubscriptionTransactionItem {
  final int id;
  final String planTitle;
  final double amount;
  final String currency;
  final String status;
  final String billingProvider;
  final String? razorpayOrderId;
  final String? razorpayPaymentId;
  final String? googlePlayOrderId;
  final String? googlePlayProductId;
  final String createdAtHuman;

  SubscriptionTransactionItem({
    required this.id,
    required this.planTitle,
    required this.amount,
    required this.currency,
    required this.status,
    this.billingProvider = 'razorpay',
    this.razorpayOrderId,
    this.razorpayPaymentId,
    this.googlePlayOrderId,
    this.googlePlayProductId,
    required this.createdAtHuman,
  });

  String get trPlanTitle => AppLanguage.translateSubscriptionTitle(planTitle);
  String get trStatus => AppLanguage.translateSubStatus(status);
  String get trCreatedAtHuman => AppLanguage.translateHumanTime(createdAtHuman);

  factory SubscriptionTransactionItem.fromJson(Map<String, dynamic> json) {
    return SubscriptionTransactionItem(
      id: (json['id'] as num?)?.toInt() ?? 0,
      planTitle: json['plan_title']?.toString() ?? 'Subscription',
      amount: (json['amount'] as num?)?.toDouble() ?? 0.0,
      currency: json['currency']?.toString() ?? 'INR',
      status: json['status']?.toString() ?? 'pending',
      billingProvider: json['billing_provider']?.toString() ?? 'razorpay',
      razorpayOrderId: _nonEmpty(json['razorpay_order_id']),
      razorpayPaymentId: _nonEmpty(json['razorpay_payment_id']),
      googlePlayOrderId: _nonEmpty(json['google_play_order_id']),
      googlePlayProductId: _nonEmpty(json['google_play_product_id']),
      createdAtHuman: json['created_at_human']?.toString() ?? '',
    );
  }
}

String? _nonEmpty(dynamic raw) {
  final trimmed = raw?.toString().trim() ?? '';
  return trimmed.isEmpty ? null : trimmed;
}

class SubscriptionHistoryData {
  final List<SubscriptionHistoryItem> subscriptions;
  final List<SubscriptionTransactionItem> transactions;

  SubscriptionHistoryData({
    this.subscriptions = const [],
    this.transactions = const [],
  });

  factory SubscriptionHistoryData.fromJson(Map<String, dynamic> json) {
    final subs = (json['subscriptions'] as List? ?? [])
        .whereType<Map<String, dynamic>>()
        .map(SubscriptionHistoryItem.fromJson)
        .toList();
    final txs = (json['transactions'] as List? ?? [])
        .whereType<Map<String, dynamic>>()
        .map(SubscriptionTransactionItem.fromJson)
        .toList();

    return SubscriptionHistoryData(subscriptions: subs, transactions: txs);
  }
}
