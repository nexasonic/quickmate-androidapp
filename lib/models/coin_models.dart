import '../core/app_language.dart';

class CoinRules {
  final int liveWorkRewardCoins;
  final int liveWorkCooldownHours;
  final int otherCardRewardCoins;
  final int otherCardCooldownDays;
  final int businessCardRewardCoins;
  final int businessCardCooldownDays;
  final int verificationRewardCoins;
  final int referralFirstCardRewardCoins;
  final int referralVerifiedRewardCoins;

  const CoinRules({
    this.liveWorkRewardCoins = 1,
    this.liveWorkCooldownHours = 24,
    this.otherCardRewardCoins = 2,
    this.otherCardCooldownDays = 30,
    this.businessCardRewardCoins = 5,
    this.businessCardCooldownDays = 365,
    this.verificationRewardCoins = 10,
    this.referralFirstCardRewardCoins = 5,
    this.referralVerifiedRewardCoins = 20,
  });

  factory CoinRules.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const CoinRules();
    return CoinRules(
      liveWorkRewardCoins: (json['live_work_reward_coins'] as num?)?.toInt() ?? 1,
      liveWorkCooldownHours: (json['live_work_cooldown_hours'] as num?)?.toInt() ?? 24,
      otherCardRewardCoins: (json['other_card_reward_coins'] as num?)?.toInt() ?? 2,
      otherCardCooldownDays: (json['other_card_cooldown_days'] as num?)?.toInt() ?? 30,
      businessCardRewardCoins: (json['business_card_reward_coins'] as num?)?.toInt() ?? 5,
      businessCardCooldownDays: (json['business_card_cooldown_days'] as num?)?.toInt() ?? 365,
      verificationRewardCoins: (json['verification_reward_coins'] as num?)?.toInt() ?? 10,
      referralFirstCardRewardCoins: (json['referral_first_card_reward_coins'] as num?)?.toInt() ?? 5,
      referralVerifiedRewardCoins: (json['referral_verified_reward_coins'] as num?)?.toInt() ?? 20,
    );
  }
}

class CoinTransactionItem {
  final int id;
  final String direction;
  final bool isCredit;
  final int amount;
  final int balanceAfter;
  final String actionType;
  final String actionLabel;
  final String description;
  final String createdAtHuman;

  const CoinTransactionItem({
    required this.id,
    required this.direction,
    required this.isCredit,
    required this.amount,
    required this.balanceAfter,
    required this.actionType,
    required this.actionLabel,
    required this.description,
    required this.createdAtHuman,
  });

  String get trActionLabel => AppLanguage.translateCoinAction(actionLabel);
  String get trCreatedAtHuman => AppLanguage.translateHumanTime(createdAtHuman);

  factory CoinTransactionItem.fromJson(Map<String, dynamic> json) {
    final direction = (json['direction'] ?? 'credit').toString();
    return CoinTransactionItem(
      id: (json['id'] as num?)?.toInt() ?? 0,
      direction: direction,
      isCredit: json['is_credit'] == true || direction == 'credit',
      amount: (json['amount'] as num?)?.toInt() ?? 0,
      balanceAfter: (json['balance_after'] as num?)?.toInt() ?? 0,
      actionType: (json['action_type'] ?? '').toString(),
      actionLabel: (json['action_label'] ?? 'Coin Activity').toString(),
      description: (json['description'] ?? '').toString(),
      createdAtHuman: (json['created_at_human'] ?? 'Recently').toString(),
    );
  }
}

class CoinSummary {
  final int coinsBalance;
  final int coinsEarned;
  final int coinsRedeemed;
  final int purchasedCount;
  final CoinRules rules;
  final List<CoinTransactionItem> transactions;

  const CoinSummary({
    required this.coinsBalance,
    required this.coinsEarned,
    required this.coinsRedeemed,
    required this.purchasedCount,
    required this.rules,
    required this.transactions,
  });

  factory CoinSummary.fromJson(Map<String, dynamic> json) {
    final txList = (json['transactions'] as List? ?? [])
        .whereType<Map<String, dynamic>>()
        .map(CoinTransactionItem.fromJson)
        .toList();

    return CoinSummary(
      coinsBalance: (json['coins_balance'] as num?)?.toInt() ?? 0,
      coinsEarned: (json['coins_earned'] as num?)?.toInt() ?? 0,
      coinsRedeemed: (json['coins_redeemed'] as num?)?.toInt() ?? 0,
      purchasedCount: (json['purchased_count'] as num?)?.toInt() ?? 0,
      rules: CoinRules.fromJson(json['rules'] as Map<String, dynamic>?),
      transactions: txList,
    );
  }
}

class GiftCardItem {
  final int id;
  final String title;
  final String? brandName;
  final String description;
  final String termsConditions;
  final String? imageUrl;
  final int coinsRequired;
  final bool isAvailable;

  const GiftCardItem({
    required this.id,
    required this.title,
    this.brandName,
    required this.description,
    required this.termsConditions,
    this.imageUrl,
    required this.coinsRequired,
    this.isAvailable = true,
  });

  factory GiftCardItem.fromJson(Map<String, dynamic> json) {
    final rawAvailable = json['is_available'];
    final rawCount = json['available_coupons_count'];
    final num? parsedCount = rawCount is num
        ? rawCount
        : (rawCount != null ? num.tryParse(rawCount.toString()) : null);
    final bool hasStockCount = parsedCount == null || parsedCount.toInt() > 0;
    final bool isAvailable = (rawAvailable is bool ? rawAvailable : true) && hasStockCount;

    return GiftCardItem(
      id: (json['id'] as num?)?.toInt() ?? 0,
      title: (json['title'] ?? 'Gift Card').toString(),
      brandName: json['brand_name']?.toString(),
      description: (json['description'] ?? '').toString(),
      termsConditions: (json['terms_conditions'] ?? '').toString(),
      imageUrl: json['image_url']?.toString(),
      coinsRequired: (json['coins_required'] as num?)?.toInt() ?? 0,
      isAvailable: isAvailable,
    );
  }
}

class PurchasedGiftCardItem {
  final int id;
  final String code;
  final int coinsSpent;
  final String redeemedAtHuman;
  final String title;
  final String? brandName;
  final String description;
  final String termsConditions;
  final String? imageUrl;

  const PurchasedGiftCardItem({
    required this.id,
    required this.code,
    required this.coinsSpent,
    required this.redeemedAtHuman,
    required this.title,
    this.brandName,
    required this.description,
    required this.termsConditions,
    this.imageUrl,
  });

  String get trRedeemedAtHuman => AppLanguage.translateHumanTime(redeemedAtHuman);

  factory PurchasedGiftCardItem.fromJson(Map<String, dynamic> json) {
    final giftCard = json['gift_card'] as Map<String, dynamic>? ?? {};
    return PurchasedGiftCardItem(
      id: (json['id'] as num?)?.toInt() ?? 0,
      code: (json['code'] ?? '').toString(),
      coinsSpent: (json['coins_spent'] as num?)?.toInt() ?? 0,
      redeemedAtHuman: (json['redeemed_at_human'] ?? 'Recently').toString(),
      title: (giftCard['title'] ?? 'Gift Card').toString(),
      brandName: giftCard['brand_name']?.toString(),
      description: (giftCard['description'] ?? '').toString(),
      termsConditions: (giftCard['terms_conditions'] ?? '').toString(),
      imageUrl: giftCard['image_url']?.toString(),
    );
  }
}

class ReferralItem {
  final int id;
  final String referredUserName;
  final String joinedAtHuman;
  final bool firstCardRewarded;
  final int firstCardCoinsAwarded;
  final bool verifiedRewarded;
  final int verifiedCoinsAwarded;
  final int totalCoins;

  const ReferralItem({
    required this.id,
    required this.referredUserName,
    required this.joinedAtHuman,
    required this.firstCardRewarded,
    required this.firstCardCoinsAwarded,
    required this.verifiedRewarded,
    required this.verifiedCoinsAwarded,
    required this.totalCoins,
  });

  factory ReferralItem.fromJson(Map<String, dynamic> json) {
    return ReferralItem(
      id: (json['id'] as num?)?.toInt() ?? 0,
      referredUserName: (json['referred_user_name'] ?? 'User').toString(),
      joinedAtHuman: (json['joined_at_human'] ?? 'Recently').toString(),
      firstCardRewarded: json['first_card_rewarded'] == true,
      firstCardCoinsAwarded: (json['first_card_coins_awarded'] as num?)?.toInt() ?? 0,
      verifiedRewarded: json['verified_rewarded'] == true,
      verifiedCoinsAwarded: (json['verified_coins_awarded'] as num?)?.toInt() ?? 0,
      totalCoins: (json['total_coins'] as num?)?.toInt() ?? 0,
    );
  }
}

class ReferralDashboardData {
  final String? referralCode;
  final String? referralLink;
  final CoinRules rules;
  final int totalInvited;
  final int firstCardCount;
  final int verifiedCount;
  final int totalCoinsEarned;
  final List<ReferralItem> referrals;

  const ReferralDashboardData({
    this.referralCode,
    this.referralLink,
    required this.rules,
    required this.totalInvited,
    required this.firstCardCount,
    required this.verifiedCount,
    required this.totalCoinsEarned,
    required this.referrals,
  });

  factory ReferralDashboardData.fromJson(Map<String, dynamic> json) {
    final stats = json['stats'] as Map<String, dynamic>? ?? {};
    final list = (json['referrals'] as List? ?? [])
        .whereType<Map<String, dynamic>>()
        .map(ReferralItem.fromJson)
        .toList();

    final rawCode = json['referral_code']?.toString().trim();
    final rawLink = json['referral_link']?.toString().trim();

    return ReferralDashboardData(
      referralCode: (rawCode != null && rawCode.isNotEmpty) ? rawCode : null,
      referralLink: (rawLink != null && rawLink.isNotEmpty) ? rawLink : null,
      rules: CoinRules.fromJson(json['rules'] as Map<String, dynamic>?),
      totalInvited: (stats['total_invited'] as num?)?.toInt() ?? 0,
      firstCardCount: (stats['first_card_count'] as num?)?.toInt() ?? 0,
      verifiedCount: (stats['verified_count'] as num?)?.toInt() ?? 0,
      totalCoinsEarned: (stats['total_coins_earned'] as num?)?.toInt() ?? 0,
      referrals: list,
    );
  }
}
