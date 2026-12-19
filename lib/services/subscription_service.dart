import '../core/api_config.dart';
import '../core/api_service.dart';
import '../core/storage_service.dart';
import 'ads_service.dart';
import '../models/subscription_models.dart';

class SubscriptionService {
  static Future<SubscriptionOverview?> fetchOverview() async {
    final response = await ApiService.get(ApiConfig.subscriptions);
    if (response.success && response.data is Map<String, dynamic>) {
      final data = response.data as Map<String, dynamic>;
      if (!data.containsKey('plans') && !data.containsKey('active_subscription')) {
        return null;
      }
      await _syncStoredSubscription(data['active_subscription']);
      return SubscriptionOverview.fromJson(data);
    }
    return null;
  }

  static Future<ApiResponse> subscribeFree(int planId) async {
    final response = await ApiService.post(
      ApiConfig.subscribeFree,
      body: {'plan_id': planId},
    );
    if (response.success && response.data is Map<String, dynamic>) {
      final data = response.data as Map<String, dynamic>;
      await _syncStoredSubscription(data['active_subscription']);
    }
    return response;
  }

  static Future<ApiResponse> initiatePayment(int planId) {
    return ApiService.post(
      ApiConfig.initiateSubscription,
      body: {'plan_id': planId},
    );
  }

  static Future<ApiResponse> verifyPayment({
    required int planId,
    required String paymentId,
    String? orderId,
    String? signature,
  }) async {
    final response = await ApiService.post(
      ApiConfig.verifySubscription,
      body: {
        'plan_id': planId,
        'razorpay_payment_id': paymentId,
        if (orderId != null && orderId.isNotEmpty) 'razorpay_order_id': orderId,
        if (signature != null && signature.isNotEmpty) 'razorpay_signature': signature,
      },
    );
    if (response.success && response.data is Map<String, dynamic>) {
      final data = response.data as Map<String, dynamic>;
      await _syncStoredSubscription(data['active_subscription']);
    }
    return response;
  }

  static Future<ApiResponse> verifyGooglePlayPurchase({
    required int planId,
    required String productId,
    required String purchaseToken,
    String? orderId,
  }) async {
    final response = await ApiService.post(
      ApiConfig.verifyGooglePlaySubscription,
      body: {
        'plan_id': planId,
        'product_id': productId,
        'purchase_token': purchaseToken,
        if (orderId != null && orderId.isNotEmpty) 'order_id': orderId,
      },
    );
    if (response.success && response.data is Map<String, dynamic>) {
      final data = response.data as Map<String, dynamic>;
      await _syncStoredSubscription(data['active_subscription']);
    }
    return response;
  }

  static Future<SubscriptionHistoryData?> fetchHistory() async {
    final response = await ApiService.get(ApiConfig.subscriptionHistory);
    if (response.success && response.data is Map<String, dynamic>) {
      return SubscriptionHistoryData.fromJson(response.data as Map<String, dynamic>);
    }
    return null;
  }

  static Future<void> _syncStoredSubscription(dynamic activeSubJson) async {
    await AdsService.syncFromApiPayload({'active_subscription': activeSubJson});
    final existing = StorageService.getUser();
    if (existing == null) return;
    final updated = Map<String, dynamic>.from(existing);
    if (activeSubJson is Map<String, dynamic>) {
      updated['active_subscription'] = activeSubJson;
    } else if (activeSubJson == null) {
      updated.remove('active_subscription');
    }
    await StorageService.saveUser(updated);
  }
}
