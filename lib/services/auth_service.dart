import 'package:google_sign_in/google_sign_in.dart';
import '../core/api_config.dart';
import '../core/api_service.dart';
import '../core/app_language.dart';
import '../core/storage_service.dart';
import '../models/user_model.dart';
import 'ads_service.dart';
import 'chat_notification_service.dart';
import 'chat_service.dart';
import 'presence_service.dart';
import 'profile_service.dart';

class AuthService {
  static Future<ApiResponse> login({
    required String email,
    required String password,
  }) async {
    final response = await ApiService.post(
      ApiConfig.login,
      body: {
        'email': email,
        'password': password,
        'device_name': 'QuickMate Mobile App',
      },
      withAuth: false,
    );

    if (response.success && response.data != null) {
      final token = response.data['token'] as String?;
      final userMap = response.data['user'] as Map<String, dynamic>?;

      if (token != null) {
        await StorageService.saveToken(token);
      }
      if (userMap != null) {
        await StorageService.saveUser(userMap);
        await ProfileService.applySyncedSettings({'user': userMap});
        await AdsService.syncFromApiPayload(userMap);
      }
      PresenceService.startPeriodicPing();
      PresenceService.pingServer();
    }

    return response;
  }

  static Future<ApiResponse> register({
    required String name,
    required String email,
    String? phone,
    required String password,
    String? referralCode,
  }) async {
    final response = await ApiService.post(
      ApiConfig.register,
      body: {
        'name': name,
        'email': email,
        'phone': phone,
        'password': password,
        'password_confirmation': password,
        if (referralCode != null && referralCode.trim().isNotEmpty)
          'referral_code': referralCode.trim().toUpperCase(),
        'account_type': 'normal',
        'device_name': 'QuickMate Mobile App',
      },
      withAuth: false,
    );

    if (response.success && response.data != null) {
      final token = response.data['token'] as String?;
      final userMap = response.data['user'] as Map<String, dynamic>?;

      if (token != null) {
        await StorageService.saveToken(token);
      }
      if (userMap != null) {
        await StorageService.saveUser(userMap);
        await ProfileService.applySyncedSettings({'user': userMap});
        await AdsService.syncFromApiPayload(userMap);
      }
      PresenceService.startPeriodicPing();
      PresenceService.pingServer();
    }

    return response;
  }

  static Future<ApiResponse> socialLogin({
    required String providerName,
    required String providerId,
    required String email,
    required String name,
    String? avatarUrl,
  }) async {
    final response = await ApiService.post(
      ApiConfig.socialLogin,
      body: {
        'provider_name': providerName,
        'provider_id': providerId,
        'email': email,
        'name': name,
        'avatar_url': avatarUrl,
        'device_name': 'QuickMate Mobile App',
      },
      withAuth: false,
    );

    if (response.success && response.data != null) {
      final token = response.data['token'] as String?;
      final userMap = response.data['user'] as Map<String, dynamic>?;

      if (token != null) {
        await StorageService.saveToken(token);
      }
      if (userMap != null) {
        await StorageService.saveUser(userMap);
        await ProfileService.applySyncedSettings({'user': userMap});
        await AdsService.syncFromApiPayload(userMap);
      }
      PresenceService.startPeriodicPing();
      PresenceService.pingServer();
    }

    return response;
  }

  /// Prompt native Google Sign-In and authenticate/register with the backend.
  /// Returns `null` if the user dismissed the Google account picker.
  static Future<ApiResponse?> signInWithGoogle() async {
    final googleSignIn = GoogleSignIn();
    await googleSignIn.signOut().catchError((_) => null);

    final googleAccount = await googleSignIn.signIn();
    if (googleAccount == null) {
      return null;
    }

    return socialLogin(
      providerName: 'google',
      providerId: googleAccount.id,
      email: googleAccount.email,
      name: googleAccount.displayName ?? googleAccount.email.split('@').first,
      avatarUrl: googleAccount.photoUrl,
    );
  }

  /// Prompt native Google Sign-In and link Google to the currently logged-in account.
  /// Returns `null` if the user dismissed the Google account picker.
  static Future<ApiResponse?> connectGoogleAccount() async {
    final googleSignIn = GoogleSignIn();
    await googleSignIn.signOut().catchError((_) => null);

    final googleAccount = await googleSignIn.signIn();
    if (googleAccount == null) {
      return null;
    }

    final response = await ApiService.post(
      ApiConfig.connectSocial,
      body: {
        'provider_name': 'google',
        'provider_id': googleAccount.id,
        'avatar_url': googleAccount.photoUrl,
      },
    );

    if (response.success && response.data is Map<String, dynamic>) {
      final userMap = response.data['user'] as Map<String, dynamic>?;
      if (userMap != null) {
        final existing = StorageService.getUser() ?? <String, dynamic>{};
        await StorageService.saveUser({...existing, ...userMap});
        await ProfileService.applySyncedSettings({'user': userMap});
        await AdsService.syncFromApiPayload(userMap);
      }
    }

    return response;
  }

  /// Save the user's selected account role (normal, freelancer, business) after first social login.
  static Future<ApiResponse> selectAccountRole(String accountType) async {
    final response = await ApiService.post(
      ApiConfig.roleSelect,
      body: {'account_type': accountType},
    );

    if (response.success && response.data is Map<String, dynamic>) {
      final userMap = response.data['user'] as Map<String, dynamic>?;
      if (userMap != null) {
        final existing = StorageService.getUser() ?? <String, dynamic>{};
        await StorageService.saveUser({...existing, ...userMap});
        await AdsService.syncFromApiPayload(userMap);
      }
    }

    return response;
  }

  static Future<void> _clearLocalSession() async {
    PresenceService.stopPeriodicPing();
    try {
      final googleSignIn = GoogleSignIn();
      if (await googleSignIn.isSignedIn()) {
        await googleSignIn.signOut();
      }
    } catch (_) {}
    await StorageService.clearSession();
    await AdsService.resetForGuestTransition();
    ChatService.resetUnreadCount();
    ChatNotificationService.resetState();
  }

  static Future<ApiResponse> logout() async {
    PresenceService.stopPeriodicPing();
    ApiResponse response;
    try {
      response = await ApiService.post(ApiConfig.logout);
    } catch (e) {
      response = ApiResponse(
        success: false,
        message: AppLanguage.trCode('logged_out_success'),
        statusCode: 500,
      );
    } finally {
      await _clearLocalSession();
    }
    return response;
  }

  static Future<ApiResponse> submitContactSupport({
    required String name,
    required String email,
    required String subject,
    required String message,
  }) {
    return ApiService.post(
      ApiConfig.supportContact,
      body: {
        'name': name.trim(),
        'email': email.trim(),
        'subject': subject.trim(),
        'message': message.trim(),
      },
      withAuth: isLoggedIn(),
    );
  }

  static Future<ApiResponse> deleteAccount({
    required String reason,
    String? details,
  }) async {
    final response = await ApiService.delete(
      ApiConfig.deleteAccount,
      body: {
        'reason': reason.trim(),
        if (details != null && details.trim().isNotEmpty) 'details': details.trim(),
      },
    );

    if (response.success) {
      await _clearLocalSession();
    }

    return response;
  }

  static UserModel? getStoredUser() {
    final map = StorageService.getUser();
    if (map != null) {
      return UserModel.fromJson(map);
    }
    return null;
  }

  static bool isLoggedIn() {
    return StorageService.hasToken();
  }
}
