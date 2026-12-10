import '../core/api_config.dart';
import '../core/api_service.dart';
import '../core/storage_service.dart';
import '../models/coin_models.dart';

class ReferralService {
  static Future<ReferralDashboardData?> fetchDashboard() async {
    final response = await ApiService.get(ApiConfig.referrals);
    if (response.success && response.data is Map<String, dynamic>) {
      final data = ReferralDashboardData.fromJson(response.data as Map<String, dynamic>);
      if (data.referralCode != null) {
        await _syncStoredCode(data.referralCode!);
      }
      return data;
    }
    return null;
  }

  static Future<ApiResponse> generateCode() async {
    final response = await ApiService.post(ApiConfig.generateReferralCode);
    if (response.success && response.data is Map<String, dynamic>) {
      final code = response.data['referral_code']?.toString();
      if (code != null && code.isNotEmpty) {
        await _syncStoredCode(code);
      }
    }
    return response;
  }

  static Future<void> _syncStoredCode(String code) async {
    final existing = StorageService.getUser();
    if (existing == null) return;
    final updated = Map<String, dynamic>.from(existing);
    updated['referral_code'] = code;
    await StorageService.saveUser(updated);
  }
}
