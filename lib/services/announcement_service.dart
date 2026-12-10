import '../core/api_config.dart';
import '../core/api_service.dart';
import '../models/announcement_model.dart';
import 'auth_service.dart';

class AnnouncementService {
  static Future<AnnouncementModel?> fetchPending() async {
    if (!AuthService.isLoggedIn()) return null;

    final response = await ApiService.get(
      ApiConfig.pendingAnnouncement,
      withAuth: true,
    );

    if (!response.success || response.data is! Map<String, dynamic>) {
      return null;
    }

    final data = response.data as Map<String, dynamic>;
    final raw = data['announcement'];
    if (raw is! Map<String, dynamic>) {
      return null;
    }

    final model = AnnouncementModel.fromJson(raw);
    if (model.id <= 0 || model.title.isEmpty) {
      return null;
    }
    return model;
  }

  static Future<bool> acknowledge(int announcementId) async {
    if (!AuthService.isLoggedIn() || announcementId <= 0) return false;

    final response = await ApiService.post(
      ApiConfig.acknowledgeAnnouncement(announcementId),
      body: const {},
      withAuth: true,
    );

    return response.success;
  }
}
