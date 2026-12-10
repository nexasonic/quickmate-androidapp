import '../core/api_config.dart';
import '../core/app_language.dart';
import '../core/app_theme.dart';
import 'card_type.dart';
import 'subscription_models.dart';

class UserModel {
  final int id;
  final String name;
  final String? email;
  final String? phone;
  final String? accountType;
  final bool roleSelected;
  final bool isVerified;
  final int coinsBalance;
  final int coinsEarned;
  final int coinsRedeemed;
  final String? referralCode;
  final bool isGoogleUser;
  final bool canImportGooglePhoto;
  final String? avatarUrl;
  final bool isOnline;
  final String? lastSeenHuman;
  final double rating;
  final int reviewsCount;
  final String? location;
  final double? latitude;
  final double? longitude;
  final bool showLocation;
  final bool showPhone;
  final bool showWhatsapp;
  final bool showSocialLinks;
  final bool allowMessages;
  final String? whatsapp;
  final String? linkedin;
  final String? instagram;
  final String? website;
  final bool notifJobAlerts;
  final bool notifMessages;
  final bool notifSound;
  final bool notifVibrate;
  final bool notifBookings;
  final bool notifPromotions;
  final int prefTheme;
  final int prefLanguage;
  final ActiveSubscriptionInfo? activeSubscription;

  UserModel({
    required this.id,
    required this.name,
    this.email,
    this.phone,
    this.accountType,
    this.roleSelected = true,
    this.isVerified = false,
    this.coinsBalance = 0,
    this.coinsEarned = 0,
    this.coinsRedeemed = 0,
    this.referralCode,
    this.isGoogleUser = false,
    this.canImportGooglePhoto = false,
    this.avatarUrl,
    this.isOnline = false,
    this.lastSeenHuman,
    this.rating = 0.0,
    this.reviewsCount = 0,
    this.location,
    this.latitude,
    this.longitude,
    this.showLocation = true,
    this.showPhone = false,
    this.showWhatsapp = false,
    this.showSocialLinks = true,
    this.allowMessages = true,
    this.whatsapp,
    this.linkedin,
    this.instagram,
    this.website,
    this.notifJobAlerts = true,
    this.notifMessages = true,
    this.notifSound = true,
    this.notifVibrate = true,
    this.notifBookings = true,
    this.notifPromotions = false,
    this.prefTheme = 1,
    this.prefLanguage = 1,
    this.activeSubscription,
  });

  bool get hasActiveSubscription => activeSubscription != null;
  String? get activePlanTitle => activeSubscription?.title;
  bool get adsEnabled => activeSubscription?.adsEnabled ?? false;
  int get adsIntervalMinutes => activeSubscription?.adsIntervalMinutes ?? 0;

  List<CardType> get allowedCardTypes =>
      CardType.allowedForAccountType(accountType);

  bool canManageCardType(CardType type) => allowedCardTypes.contains(type);

  factory UserModel.fromJson(Map<String, dynamic> json) {
    final profile = json['profile'] as Map<String, dynamic>? ?? {};
    final userMap = json['user'] as Map<String, dynamic>? ?? {};

    final rawAvatar = json['avatar_url']?.toString() ??
        json['avatar']?.toString() ??
        profile['avatar_url']?.toString() ??
        profile['avatar']?.toString() ??
        profile['propic']?.toString() ??
        userMap['avatar_url']?.toString() ??
        userMap['avatar']?.toString();

    final int rawId = json['id'] is int
        ? json['id']
        : (int.tryParse(json['id']?.toString() ?? '') ?? (userMap['id'] is int ? userMap['id'] : 0));

    double? parseCoord(dynamic val) {
      if (val == null) return null;
      if (val is num) return val.toDouble() != 0 ? val.toDouble() : null;
      if (val is String) {
        final d = double.tryParse(val);
        return d != null && d != 0 ? d : null;
      }
      return null;
    }

    bool parseBoolFlag(dynamic val, bool fallback) {
      if (val == null) return fallback;
      if (val is bool) return val;
      if (val is num) return val.toInt() != 0;
      final s = val.toString().trim().toLowerCase();
      if (s == '1' || s == 'true' || s == 'yes') return true;
      if (s == '0' || s == 'false' || s == 'no' || s == 'hidden' || s == 'disabled') return false;
      return fallback;
    }

    final double? parsedLat = parseCoord(json['latitude']) ?? parseCoord(profile['latitude']) ?? parseCoord(userMap['latitude']);
    final double? parsedLng = parseCoord(json['longitude']) ?? parseCoord(profile['longitude']) ?? parseCoord(userMap['longitude']);

    final bool parsedShowLoc = (json['show_location'] != false &&
        json['show_location'] != 0 &&
        json['privacy_show_location'] != false &&
        json['privacy_show_location'] != 0 &&
        profile['show_location'] != false &&
        profile['show_location'] != 0 &&
        userMap['show_location'] != false &&
        userMap['show_location'] != 0);

    bool parseAllowMessagesFlag() {
      final rawFlag = json['allow_messages'] ?? profile['allow_messages'] ?? userMap['allow_messages'];
      if (rawFlag != null) return parseBoolFlag(rawFlag, true);
      final rawStr = (json['privacy_allow_messages'] ?? profile['privacy_allow_messages'] ?? userMap['privacy_allow_messages'])
          ?.toString()
          .trim()
          .toLowerCase();
      if (rawStr == 'no one' || rawStr == 'none' || rawStr == 'off' || rawStr == '0' || rawStr == 'false') {
        return false;
      }
      return true;
    }

    String? pickNonEmpty(String key) {
      final v = (json[key] ?? profile[key] ?? userMap[key])?.toString().trim();
      return (v != null && v.isNotEmpty && v.toLowerCase() != 'null') ? v : null;
    }

    final dynamic rawTheme = profile['pref_theme'] ?? json['pref_theme'] ?? userMap['pref_theme'];
    final dynamic rawLang = profile['pref_language'] ?? json['pref_language'] ?? userMap['pref_language'];

    final int parsedTheme = rawTheme is num
        ? rawTheme.toInt()
        : (rawTheme != null ? themeModeToInt(rawTheme.toString()) : 0);
    final int parsedLang = rawLang is num
        ? rawLang.toInt()
        : (rawLang != null ? AppLanguage.languageCodeToInt(rawLang.toString()) : 1);

    final dynamic rawRoleSelected = json.containsKey('role_selected')
        ? json['role_selected']
        : (userMap.containsKey('role_selected') ? userMap['role_selected'] : null);
    final bool parsedRoleSelected = rawRoleSelected == null
        ? true
        : parseBoolFlag(rawRoleSelected, true);

    final bool parsedIsGoogleUser = parseBoolFlag(
      json['is_google_user'] ?? userMap['is_google_user'] ?? profile['is_google_user'],
      false,
    );

    final bool parsedCanImportGooglePhoto = parseBoolFlag(
      json['can_import_google_photo'] ?? userMap['can_import_google_photo'] ?? profile['can_import_google_photo'],
      false,
    );

    return UserModel(
      id: rawId,
      name: json['name'] ?? userMap['name'] ?? AppLanguage.trCode('user_profile'),
      email: json['email'] ?? userMap['email'],
      phone: json['phone'] ?? userMap['phone'],
      accountType: json['account_type'] ?? userMap['account_type'],
      roleSelected: parsedRoleSelected,
      isVerified: json['is_verified'] == true ||
          json['is_verified'] == 1 ||
          profile['is_verified'] == true ||
          profile['identity_verified'] == true,
      coinsBalance: (json['coins_balance'] as num?)?.toInt() ??
          (userMap['coins_balance'] as num?)?.toInt() ??
          0,
      coinsEarned: (json['coins_earned'] as num?)?.toInt() ??
          (userMap['coins_earned'] as num?)?.toInt() ??
          0,
      coinsRedeemed: (json['coins_redeemed'] as num?)?.toInt() ??
          (userMap['coins_redeemed'] as num?)?.toInt() ??
          0,
      referralCode: pickNonEmpty('referral_code'),
      isGoogleUser: parsedIsGoogleUser,
      canImportGooglePhoto: parsedCanImportGooglePhoto,
      avatarUrl: rawAvatar != null && rawAvatar.isNotEmpty
          ? ApiConfig.fixImageUrl(rawAvatar)
          : null,
      isOnline: json['is_online'] == true || json['is_online'] == 1,
      lastSeenHuman: json['last_seen_human']?.toString(),
      rating: json['rating'] != null ? (json['rating'] as num).toDouble() : 0.0,
      reviewsCount: json['reviews_count'] != null ? (json['reviews_count'] as num).toInt() : 0,
      location: json['location']?.toString() ?? profile['location']?.toString() ?? userMap['location']?.toString(),
      latitude: parsedLat,
      longitude: parsedLng,
      showLocation: parsedShowLoc,
      showPhone: parseBoolFlag(json['show_phone'] ?? profile['show_phone'] ?? userMap['show_phone'], false),
      showWhatsapp: parseBoolFlag(json['show_whatsapp'] ?? profile['show_whatsapp'] ?? userMap['show_whatsapp'], false),
      showSocialLinks: parseBoolFlag(json['show_social_links'] ?? profile['show_social_links'] ?? userMap['show_social_links'], true),
      allowMessages: parseAllowMessagesFlag(),
      whatsapp: pickNonEmpty('whatsapp'),
      linkedin: pickNonEmpty('linkedin'),
      instagram: pickNonEmpty('instagram'),
      website: pickNonEmpty('website'),
      notifJobAlerts: parseBoolFlag(profile['notif_job_alerts'] ?? json['notif_job_alerts'] ?? userMap['notif_job_alerts'], true),
      notifMessages: parseBoolFlag(profile['notif_messages'] ?? json['notif_messages'] ?? userMap['notif_messages'], true),
      notifSound: parseBoolFlag(profile['notif_sound'] ?? json['notif_sound'] ?? userMap['notif_sound'], true),
      notifVibrate: parseBoolFlag(profile['notif_vibrate'] ?? json['notif_vibrate'] ?? userMap['notif_vibrate'], true),
      notifBookings: parseBoolFlag(profile['notif_bookings'] ?? json['notif_bookings'] ?? userMap['notif_bookings'], true),
      notifPromotions: parseBoolFlag(profile['notif_promotions'] ?? json['notif_promotions'] ?? userMap['notif_promotions'], false),
      prefTheme: parsedTheme,
      prefLanguage: parsedLang,
      activeSubscription: json['active_subscription'] is Map<String, dynamic>
          ? ActiveSubscriptionInfo.fromJson(json['active_subscription'] as Map<String, dynamic>)
          : (userMap['active_subscription'] is Map<String, dynamic>
              ? ActiveSubscriptionInfo.fromJson(userMap['active_subscription'] as Map<String, dynamic>)
              : null),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'email': email,
      'phone': phone,
      'account_type': accountType,
      'role_selected': roleSelected,
      'is_verified': isVerified,
      'coins_balance': coinsBalance,
      'coins_earned': coinsEarned,
      'coins_redeemed': coinsRedeemed,
      if (referralCode != null) 'referral_code': referralCode,
      'is_google_user': isGoogleUser,
      'can_import_google_photo': canImportGooglePhoto,
      'avatar_url': avatarUrl,
      'is_online': isOnline,
      'rating': rating,
      'reviews_count': reviewsCount,
      if (location != null) 'location': location,
      if (latitude != null) 'latitude': latitude,
      if (longitude != null) 'longitude': longitude,
      'show_location': showLocation,
      'show_phone': showPhone,
      'show_whatsapp': showWhatsapp,
      'show_social_links': showSocialLinks,
      'allow_messages': allowMessages,
      if (whatsapp != null) 'whatsapp': whatsapp,
      if (linkedin != null) 'linkedin': linkedin,
      if (instagram != null) 'instagram': instagram,
      if (website != null) 'website': website,
      'notif_job_alerts': notifJobAlerts,
      'notif_messages': notifMessages,
      'notif_sound': notifSound,
      'notif_vibrate': notifVibrate,
      'notif_bookings': notifBookings,
      'notif_promotions': notifPromotions,
      'pref_theme': prefTheme,
      'pref_language': prefLanguage,
      if (activeSubscription != null) 'active_subscription': activeSubscription!.toJson(),
    };
  }
}
