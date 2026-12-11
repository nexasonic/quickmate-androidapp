import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'app_language.dart';

class StorageService {
  static const String _tokenKey = 'auth_token';
  static const String _userKey = 'user_profile';
  static const String _themeKey = 'app_theme_mode';
  static const String _languageKey = 'app_language_code';

  // Push Notifications & Privacy Keys
  static const String _notifJobAlertsKey = 'notif_job_alerts';
  static const String _notifMessagesKey = 'notif_messages';
  static const String _notifSoundKey = 'notif_sound';
  static const String _notifVibrateKey = 'notif_vibrate';
  static const String _notifPromotionsKey = 'notif_promotions';
  static const String _privacyShowLocationKey = 'privacy_show_location';
  static const String _privacyShowPhoneKey = 'privacy_show_phone';
  static const String _privacyShowWhatsappKey = 'privacy_show_whatsapp';
  static const String _privacyShowSocialLinksKey = 'privacy_show_social_links';
  static const String _privacyAllowMessagesKey = 'privacy_allow_messages';
  static const String _bgLocationDisclosureShownKey = 'bg_location_disclosure_shown';
  static const String _notifiedChatFingerprintsKey = 'notified_chat_fingerprints';
  static const String _guestViewerKey = 'guest_card_viewer_key';

  static SharedPreferences? _prefs;

  static Future<void> init() async {
    _prefs ??= await SharedPreferences.getInstance();
  }

  @visibleForTesting
  static Future<void> reloadForTest() async {
    _prefs = await SharedPreferences.getInstance();
  }

  // Language Settings Management
  static Future<bool> saveLanguageCode(String code) async {
    await init();
    return await _prefs!.setString(_languageKey, code);
  }

  static String getLanguageCode() {
    return _prefs?.getString(_languageKey) ?? 'en';
  }

  // Theme Settings Management
  static Future<bool> saveThemeMode(String mode) async {
    await init();
    return await _prefs!.setString(_themeKey, mode);
  }

  static String getThemeMode() {
    return _prefs?.getString(_themeKey) ?? 'System';
  }

  // Push Notifications & Privacy Preference Management
  static Future<bool> saveNotifJobAlerts(bool value) async {
    await init();
    return await _prefs!.setBool(_notifJobAlertsKey, value);
  }

  static bool getNotifJobAlerts() {
    return _prefs?.getBool(_notifJobAlertsKey) ?? true;
  }

  static Future<bool> saveNotifMessages(bool value) async {
    await init();
    return await _prefs!.setBool(_notifMessagesKey, value);
  }

  static bool getNotifMessages() {
    return _prefs?.getBool(_notifMessagesKey) ?? true;
  }

  static Future<bool> saveNotifSound(bool value) async {
    await init();
    return await _prefs!.setBool(_notifSoundKey, value);
  }

  static bool getNotifSound() {
    return _prefs?.getBool(_notifSoundKey) ?? true;
  }

  static Future<bool> saveNotifVibrate(bool value) async {
    await init();
    return await _prefs!.setBool(_notifVibrateKey, value);
  }

  static bool getNotifVibrate() {
    return _prefs?.getBool(_notifVibrateKey) ?? true;
  }

  static Map<int, String> getNotifiedChatFingerprints() {
    final raw = _prefs?.getString(_notifiedChatFingerprintsKey);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final result = <int, String>{};
      decoded.forEach((key, value) {
        final convoId = int.tryParse(key);
        if (convoId != null && value != null) {
          result[convoId] = value.toString();
        }
      });
      return result;
    } catch (_) {
      return {};
    }
  }

  static Future<bool> saveNotifiedChatFingerprints(Map<int, String> map) async {
    await init();
    final encoded = <String, String>{};
    map.forEach((key, value) {
      encoded[key.toString()] = value;
    });
    return await _prefs!.setString(_notifiedChatFingerprintsKey, jsonEncode(encoded));
  }

  static Future<bool> saveNotifPromotions(bool value) async {
    await init();
    return await _prefs!.setBool(_notifPromotionsKey, value);
  }

  static bool getNotifPromotions() {
    return _prefs?.getBool(_notifPromotionsKey) ?? true;
  }

  static Future<bool> savePrivacyShowLocation(bool value) async {
    await init();
    return await _prefs!.setBool(_privacyShowLocationKey, value);
  }

  static bool getPrivacyShowLocation() {
    return _prefs?.getBool(_privacyShowLocationKey) ?? true;
  }

  static Future<bool> savePrivacyShowPhone(bool value) async {
    await init();
    return await _prefs!.setBool(_privacyShowPhoneKey, value);
  }

  static bool getPrivacyShowPhone() {
    return _prefs?.getBool(_privacyShowPhoneKey) ?? false;
  }

  static Future<bool> savePrivacyShowWhatsapp(bool value) async {
    await init();
    return await _prefs!.setBool(_privacyShowWhatsappKey, value);
  }

  static bool getPrivacyShowWhatsapp() {
    return _prefs?.getBool(_privacyShowWhatsappKey) ?? false;
  }

  static Future<bool> savePrivacyShowSocialLinks(bool value) async {
    await init();
    return await _prefs!.setBool(_privacyShowSocialLinksKey, value);
  }

  static bool getPrivacyShowSocialLinks() {
    return _prefs?.getBool(_privacyShowSocialLinksKey) ?? true;
  }

  static Future<bool> savePrivacyAllowMessages(bool value) async {
    await init();
    return await _prefs!.setBool(_privacyAllowMessagesKey, value);
  }

  static bool getPrivacyAllowMessages() {
    return _prefs?.getBool(_privacyAllowMessagesKey) ?? true;
  }

  static Future<bool> saveBackgroundLocationDisclosureShown(bool value) async {
    await init();
    return await _prefs!.setBool(_bgLocationDisclosureShownKey, value);
  }

  static bool hasShownBackgroundLocationDisclosure() {
    return _prefs?.getBool(_bgLocationDisclosureShownKey) ?? false;
  }

  // Token Management
  static Future<bool> saveToken(String token) async {
    await init();
    return await _prefs!.setString(_tokenKey, token);
  }

  static String? getToken() {
    return _prefs?.getString(_tokenKey);
  }

  static bool hasToken() {
    final token = getToken();
    return token != null && token.isNotEmpty;
  }

  // User Profile Cache
  static Future<bool> saveUser(Map<String, dynamic> userMap) async {
    await init();
    return await _prefs!.setString(_userKey, jsonEncode(userMap));
  }

  static Map<String, dynamic>? getUser() {
    final userJson = _prefs?.getString(_userKey);
    if (userJson == null || userJson.isEmpty) return null;
    try {
      return jsonDecode(userJson) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  // Guest / Unauthenticated Live GPS Location Cache
  static const String _latKey = 'guest_latitude';
  static const String _lngKey = 'guest_longitude';
  static const String _placeKey = 'guest_place_name';

  static Future<void> saveGuestLocation(double lat, double lng, String placeName) async {
    await init();
    await _prefs?.setDouble(_latKey, lat);
    await _prefs?.setDouble(_lngKey, lng);
    await _prefs?.setString(_placeKey, placeName);
  }

  static Map<String, dynamic>? getGuestLocation() {
    final lat = _prefs?.getDouble(_latKey);
    final lng = _prefs?.getDouble(_lngKey);
    final place = _prefs?.getString(_placeKey);

    if (lat != null && lng != null) {
      return {
        'latitude': lat,
        'longitude': lng,
        'place_name': place ?? AppLanguage.trCode('location_available'),
      };
    }
    return null;
  }

  static Future<String> getOrCreateGuestViewerKey() async {
    await init();
    final existing = _prefs?.getString(_guestViewerKey);
    if (existing != null && existing.isNotEmpty) return existing;
    final generated = 'qm_${DateTime.now().microsecondsSinceEpoch}';
    await _prefs?.setString(_guestViewerKey, generated);
    return generated;
  }

  // AdMob Interstitial Cooldown & Cached Policy Config
  static const String _lastAdShownAtMsKey = 'ads_last_shown_at_ms';
  static const String _adsConfigKey = 'ads_effective_config';

  static Future<bool> saveLastAdShownAtMs(int timestampMs) async {
    await init();
    return await _prefs!.setInt(_lastAdShownAtMsKey, timestampMs);
  }

  static int? getLastAdShownAtMs() {
    return _prefs?.getInt(_lastAdShownAtMsKey);
  }

  static Future<bool> saveAdsConfig({
    required bool adsEnabled,
    required int adsIntervalMinutes,
  }) async {
    await init();
    return await _prefs!.setString(
      _adsConfigKey,
      jsonEncode({
        'ads_enabled': adsEnabled,
        'ads_interval_minutes': adsIntervalMinutes,
      }),
    );
  }

  static Map<String, dynamic>? getAdsConfig() {
    final raw = _prefs?.getString(_adsConfigKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      return jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  @visibleForTesting
  static Future<void> resetForTest() async {
    _prefs = null;
    await init();
  }

  // Clear Session
  static Future<void> clearSession() async {
    await init();
    final preservedGuestKey = _prefs?.getString(_guestViewerKey);
    final preservedLastAdShownAtMs = _prefs?.getInt(_lastAdShownAtMsKey);
    await _prefs?.clear();
    if (preservedGuestKey != null && preservedGuestKey.isNotEmpty) {
      await _prefs?.setString(_guestViewerKey, preservedGuestKey);
    }
    if (preservedLastAdShownAtMs != null && preservedLastAdShownAtMs > 0) {
      await _prefs?.setInt(_lastAdShownAtMsKey, preservedLastAdShownAtMs);
    }
  }
}
