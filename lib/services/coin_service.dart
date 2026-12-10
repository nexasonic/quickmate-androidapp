import '../core/api_config.dart';
import '../core/api_service.dart';
import '../core/storage_service.dart';
import '../models/coin_models.dart';

class CoinService {
  static Future<CoinSummary?> fetchSummary() async {
    final response = await ApiService.get(ApiConfig.coinsSummary);
    if (response.success && response.data is Map<String, dynamic>) {
      final summary = CoinSummary.fromJson(response.data as Map<String, dynamic>);
      await _syncStoredBalances(
        balance: summary.coinsBalance,
        earned: summary.coinsEarned,
        redeemed: summary.coinsRedeemed,
      );
      return summary;
    }
    return null;
  }

  static Future<List<GiftCardItem>> fetchGiftCards({String? search}) async {
    final response = await ApiService.get(ApiConfig.coinGiftCards(search: search));
    if (response.success && response.data is List) {
      return (response.data as List)
          .whereType<Map<String, dynamic>>()
          .map(GiftCardItem.fromJson)
          .toList();
    }
    return [];
  }

  static Future<List<PurchasedGiftCardItem>> fetchPurchasedCards({String? search}) async {
    final response = await ApiService.get(ApiConfig.purchasedGiftCards(search: search));
    if (response.success && response.data is List) {
      return (response.data as List)
          .whereType<Map<String, dynamic>>()
          .map(PurchasedGiftCardItem.fromJson)
          .toList();
    }
    return [];
  }

  static Future<ApiResponse> redeemGiftCard(int giftCardId) async {
    final response = await ApiService.post(ApiConfig.redeemGiftCard(giftCardId));
    if (response.success && response.data is Map<String, dynamic>) {
      final data = response.data as Map<String, dynamic>;
      await _syncStoredBalances(
        balance: (data['coins_balance'] as num?)?.toInt(),
        earned: (data['coins_earned'] as num?)?.toInt(),
        redeemed: (data['coins_redeemed'] as num?)?.toInt(),
      );
    }
    return response;
  }

  static Future<void> _syncStoredBalances({
    int? balance,
    int? earned,
    int? redeemed,
  }) async {
    final existing = StorageService.getUser();
    if (existing == null) return;
    final updated = Map<String, dynamic>.from(existing);
    if (balance != null) updated['coins_balance'] = balance;
    if (earned != null) updated['coins_earned'] = earned;
    if (redeemed != null) updated['coins_redeemed'] = redeemed;
    await StorageService.saveUser(updated);
  }
}
