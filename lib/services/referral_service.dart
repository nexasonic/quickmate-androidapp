import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../core/api_config.dart';
import '../core/api_service.dart';
import '../core/storage_service.dart';
import '../models/coin_models.dart';

class ReferralService {
  static const String referCoverAssetPath = 'assets/images/refer_cover.jpg';
  static const String _shareSubject = 'Quickmate – Find Local Services & Live Works Near You!';

  @visibleForTesting
  static Future<ShareResult> Function(ShareParams params)? shareHandlerOverride;

  static String resolveReferralLink(String code, String? rawLink) {
    final trimmed = rawLink?.trim() ?? '';
    if (trimmed.isNotEmpty) return trimmed;
    return '${ApiConfig.originUrl}/register?ref=${Uri.encodeQueryComponent(code.trim())}';
  }

  static String buildShareMessage({
    required String code,
    required String link,
  }) {
    return '''🚀✨ *Introducing Quickmate!* 💙

Your one-stop platform to find local services and connect with nearby service professionals! 🛠️👨‍🔧

📍 Find Nearby Workers
💼 Create Service Cards
🟢 Discover Live Workers Around You
👤 Showcase Your Skills & Profile

Whether you're looking for work or offering a service, *Quickmate brings opportunities closer to you!* 🤝

🌟 *Quickmate – Find Local Services & Live Works Near You!*

📲 Check it out and be part of the Quickmate community! 💙🚀

🎁 Referral Code: $code
🔗 Join here: $link''';
  }

  static Future<ShareResult> shareReferralInvite({
    required String code,
    String? link,
    Rect? sharePositionOrigin,
  }) async {
    final resolvedLink = resolveReferralLink(code, link);
    final message = buildShareMessage(code: code, link: resolvedLink);
    final sharer = shareHandlerOverride ?? SharePlus.instance.share;

    List<XFile>? files;
    try {
      final byteData = await rootBundle.load(referCoverAssetPath);
      final bytes = byteData.buffer.asUint8List(
        byteData.offsetInBytes,
        byteData.lengthInBytes,
      );
      if (!kIsWeb) {
        try {
          final tempDir = await getTemporaryDirectory();
          final file = File('${tempDir.path}/quickmate_invite.jpg');
          await file.writeAsBytes(bytes, flush: true);
          files = [
            XFile(
              file.path,
              mimeType: 'image/jpeg',
              name: 'quickmate_invite.jpg',
            ),
          ];
        } catch (_) {
          files = [
            XFile.fromData(
              bytes,
              mimeType: 'image/jpeg',
              name: 'quickmate_invite.jpg',
            ),
          ];
        }
      } else {
        files = [
          XFile.fromData(
            bytes,
            mimeType: 'image/jpeg',
            name: 'quickmate_invite.jpg',
          ),
        ];
      }
    } catch (_) {
      files = null;
    }

    final hasFiles = files != null && files.isNotEmpty;
    return sharer(
      ShareParams(
        files: hasFiles ? files : null,
        fileNameOverrides: hasFiles ? const ['quickmate_invite.jpg'] : null,
        text: message,
        subject: _shareSubject,
        sharePositionOrigin: sharePositionOrigin,
      ),
    );
  }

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
