import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../core/api_config.dart';
import '../core/app_language.dart';
import '../services/presence_service.dart';
import 'card_type.dart';
import 'category_model.dart';
import 'user_model.dart';

double? calculateDistanceKm({
  double? lat1,
  double? lon1,
  double? lat2,
  double? lon2,
}) {
  if (lat1 == null || lon1 == null || lat2 == null || lon2 == null) {
    return null;
  }
  const double earthRadiusKm = 6371.0;
  final dLat = (lat2 - lat1) * math.pi / 180.0;
  final dLon = (lon2 - lon1) * math.pi / 180.0;

  final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(lat1 * math.pi / 180.0) *
          math.cos(lat2 * math.pi / 180.0) *
          math.sin(dLon / 2) *
          math.sin(dLon / 2);

  final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  return earthRadiusKm * c;
}

String translateLastSeenHuman(BuildContext context, String? raw) {
  if (raw == null || raw.trim().isEmpty) return context.tr('offline');
  final cleaned = raw
      .replaceAll('Last seen ', '')
      .replaceAll('last seen ', '')
      .replaceAll('seen ', '')
      .replaceAll('Last ', '')
      .trim();
  final lower = cleaned.toLowerCase();
  if (lower.isEmpty || lower == 'offline') return context.tr('offline');
  if (lower.contains('just now') || lower.contains('moments ago') || lower.contains('sec')) {
    return context.tr('just_now');
  }
  final numMatch = RegExp(r'\d+').stringMatch(lower);
  if (numMatch != null) {
    if (lower.contains('min') || RegExp(r'\d+\s*m\b').hasMatch(lower)) {
      return '$numMatch ${context.tr('mins_ago')}';
    }
    if (lower.contains('hour') || lower.contains('hr') || RegExp(r'\d+\s*h\b').hasMatch(lower)) {
      return '$numMatch ${context.tr('hours_ago')}';
    }
    if (lower.contains('day') || RegExp(r'\d+\s*d\b').hasMatch(lower)) {
      return '$numMatch ${context.tr('days_ago')}';
    }
    if (lower.contains('month') || lower.contains('mo')) {
      return '$numMatch ${context.tr('months_ago')}';
    }
  }
  return cleaned;
}

String formatTimeAgoString(String? dateStr) {
  if (dateStr == null || dateStr.isEmpty) return 'Just now';
  try {
    final dt = DateTime.parse(dateStr).toLocal();
    final diff = DateTime.now().difference(dt);

    if (diff.inSeconds < 60) {
      return 'Just now';
    } else if (diff.inMinutes < 60) {
      return '${diff.inMinutes}m ago';
    } else if (diff.inHours < 24) {
      return '${diff.inHours}h ago';
    } else if (diff.inDays < 30) {
      return '${diff.inDays}d ago';
    } else {
      return '${(diff.inDays / 30).floor()}mo ago';
    }
  } catch (_) {
    return dateStr;
  }
}

class CardReviewModel {
  final int id;
  final int? reviewerId;
  final double rating;
  final String review;
  final String? createdAt;
  final String reviewerName;
  final String? reviewerAvatar;
  final int? cardId;
  final int? cardType;
  final String? cardTitle;

  CardReviewModel({
    required this.id,
    this.reviewerId,
    required this.rating,
    required this.review,
    this.createdAt,
    required this.reviewerName,
    this.reviewerAvatar,
    this.cardId,
    this.cardType,
    this.cardTitle,
  });

  factory CardReviewModel.fromJson(Map<String, dynamic> json) {
    final reviewer = json['reviewer'] as Map<String, dynamic>? ?? {};
    final rawName = reviewer['name']?.toString() ?? json['name']?.toString() ?? json['reviewer_name']?.toString() ?? AppLanguage.trCode('reviewer_fallback');
    final rawAvatar = reviewer['avatar_url']?.toString() ?? json['avatar']?.toString() ?? json['reviewer_avatar']?.toString();
    final rawReviewerId = json['reviewer_id'] is int ? json['reviewer_id'] : (reviewer['id'] is int ? reviewer['id'] : null);

    return CardReviewModel(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id']?.toString() ?? '0') ?? 0,
      reviewerId: rawReviewerId,
      rating: json['rating'] != null ? (json['rating'] as num).toDouble() : 5.0,
      review: json['review']?.toString() ?? json['comment']?.toString() ?? '',
      createdAt: json['created_at']?.toString() ?? json['date']?.toString(),
      reviewerName: rawName,
      reviewerAvatar: rawAvatar != null ? ApiConfig.fixImageUrl(rawAvatar) : null,
      cardId: json['card_id'] is int ? json['card_id'] : int.tryParse(json['card_id']?.toString() ?? '0'),
      cardType: json['card_type'] is int ? json['card_type'] : int.tryParse(json['card_type']?.toString() ?? '0'),
      cardTitle: json['card_title']?.toString(),
    );
  }
}

class BusinessItemModel {
  final int id;
  final String name;
  final String? description;
  final double? price;
  final String? formattedPrice;
  final String currency;
  final String? category;
  final String? imageUrl;
  final bool isAvailable;
  final int sortOrder;
  final String? updatedAtHuman;

  BusinessItemModel({
    required this.id,
    required this.name,
    this.description,
    this.price,
    this.formattedPrice,
    this.currency = 'INR',
    this.category,
    this.imageUrl,
    this.isAvailable = true,
    this.sortOrder = 0,
    this.updatedAtHuman,
  });

  factory BusinessItemModel.fromJson(Map<String, dynamic> json) {
    final rawImg = json['image_url']?.toString() ?? json['image_path']?.toString();
    final double? parsedPrice = json['price'] is num
        ? (json['price'] as num).toDouble()
        : double.tryParse(json['price']?.toString() ?? '');
    final String? rawFormatted = json['formatted_price']?.toString();
    String? fallbackFormatted;
    if (rawFormatted == null || rawFormatted.isEmpty) {
      if (parsedPrice != null) {
        final pStr = parsedPrice % 1 == 0
            ? parsedPrice.toInt().toString()
            : parsedPrice.toStringAsFixed(2);
        fallbackFormatted = '₹$pStr';
      }
    }
    return BusinessItemModel(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id']?.toString() ?? '0') ?? 0,
      name: json['name']?.toString() ?? '',
      description: json['description']?.toString(),
      price: parsedPrice,
      formattedPrice: (rawFormatted != null && rawFormatted.isNotEmpty)
          ? rawFormatted
          : fallbackFormatted,
      currency: json['currency']?.toString() ?? 'INR',
      category: json['category']?.toString(),
      imageUrl: rawImg != null && rawImg.isNotEmpty ? ApiConfig.fixImageUrl(rawImg) : null,
      isAvailable: json['is_available'] == null
          ? true
          : (json['is_available'] == true || json['is_available'] == 1),
      sortOrder: json['sort_order'] is int
          ? json['sort_order']
          : int.tryParse(json['sort_order']?.toString() ?? '0') ?? 0,
      updatedAtHuman: json['updated_at_human']?.toString(),
    );
  }
}

class BusinessPostModel {
  final int id;
  final String title;
  final String? description;
  final String postType;
  final String? badgeText;
  final String? imageUrl;
  final bool isActive;
  final String? postedAtHuman;
  final String? updatedAtHuman;

  BusinessPostModel({
    required this.id,
    required this.title,
    this.description,
    this.postType = 'offer',
    this.badgeText,
    this.imageUrl,
    this.isActive = true,
    this.postedAtHuman,
    this.updatedAtHuman,
  });

  factory BusinessPostModel.fromJson(Map<String, dynamic> json) {
    final rawImg = json['image_url']?.toString() ?? json['image_path']?.toString();
    return BusinessPostModel(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id']?.toString() ?? '0') ?? 0,
      title: json['title']?.toString() ?? '',
      description: json['description']?.toString(),
      postType: json['post_type']?.toString() ?? 'offer',
      badgeText: json['badge_text']?.toString(),
      imageUrl: rawImg != null && rawImg.isNotEmpty ? ApiConfig.fixImageUrl(rawImg) : null,
      isActive: json['is_active'] == null
          ? true
          : (json['is_active'] == true || json['is_active'] == 1),
      postedAtHuman: json['posted_at_human']?.toString() ?? json['posted_at']?.toString(),
      updatedAtHuman: json['updated_at_human']?.toString() ?? json['updated_at']?.toString(),
    );
  }
}

typedef QuickCardModel = LiveWorkCardModel;

class LiveWorkCardModel {
  final int id;
  final String title;
  final String? description;
  final double? price;
  final String? priceType;
  final String? priceUnit;
  final String currency;
  final String? location;
  final String? serviceArea;
  final double? latitude;
  final double? longitude;
  final double? distanceKm;
  final int status; // 1: Active, 2: Paused
  final int viewsCount;
  final double rating;
  final int reviewsCount;
  final int cardReviewsCount;
  final String? thumbnailUrl;
  final List<String> images;
  final List<Map<String, dynamic>> rawMedias;
  final List<CardReviewModel> reviews;
  final List<String> tags;
  final String? expiresAt;
  final bool isExpiredFlag;
  final int? expiryHours;
  final int? expiryDays;
  final String? expiryText;
  final String? availability;
  final String? cardType;
  final int? cardTypeId;
  final CategoryModel? category;
  final UserModel? user;
  bool isFavorite;
  final bool isOwnCard;
  final String? createdAt;
  final String? updatedAt;
  final String? locationUpdatedAt;

  // Live Work fields
  final String? workType;
  final int? experienceYears;
  final bool isUrgent;
  final List<String> skills;

  // Service fields
  final String? availableFromDay;
  final String? availableToDay;
  final String? availableFromTime;
  final String? availableToTime;
  final String? availableDays;
  final String? availableTiming;
  final List<String> toolsUsed;

  // Transport fields
  final String? transportType;
  final String? transportTypeLabel;
  final String? vehicleMake;
  final String? vehicleModel;
  final String? vehicleLabel;
  final int? passengerCapacity;
  final String? cargoSize;
  final String? capacityDisplay;
  final List<String> features;
  final bool useLiveLocation;

  // Job fields
  final String? jobType;
  final String? salaryType;
  final double? salaryMin;
  final double? salaryMax;
  final List<String> skillsRequired;
  final String? experienceRequired;
  final String? educationRequired;
  final int? vacancies;
  final bool isRemote;

  // Freelancer fields
  final String? expertiseLevel;
  final String? rateType;
  final double? rateMin;
  final double? rateMax;
  final String? portfolioUrl;

  // Business fields
  final String? businessName;
  final String? businessType;
  final String? industry;
  final String? email;
  final Map<String, dynamic>? workingHours;
  final String? workingHoursDisplay;
  final Map<String, String> socialLinks;
  final bool businessVerified;
  final int itemsCount;
  final int postsCount;
  final BusinessPostModel? latestPost;
  final BusinessItemModel? featuredItem;
  final List<BusinessItemModel> businessItems;
  final List<BusinessPostModel> businessPosts;

  LiveWorkCardModel({
    required this.id,
    required this.title,
    this.description,
    this.price,
    this.priceType,
    this.priceUnit,
    this.currency = 'INR',
    this.location,
    this.serviceArea,
    this.latitude,
    this.longitude,
    this.distanceKm,
    this.status = 1,
    this.viewsCount = 0,
    this.rating = 0.0,
    this.reviewsCount = 0,
    this.cardReviewsCount = 0,
    this.thumbnailUrl,
    this.images = const [],
    this.rawMedias = const [],
    this.reviews = const [],
    this.tags = const [],
    this.expiresAt,
    this.isExpiredFlag = false,
    this.expiryHours,
    this.expiryDays,
    this.expiryText,
    this.availability,
    this.cardType,
    this.cardTypeId,
    this.category,
    this.user,
    this.isFavorite = false,
    this.isOwnCard = false,
    this.createdAt,
    this.updatedAt,
    this.locationUpdatedAt,
    this.workType,
    this.experienceYears,
    this.isUrgent = false,
    this.skills = const [],
    this.availableFromDay,
    this.availableToDay,
    this.availableFromTime,
    this.availableToTime,
    this.availableDays,
    this.availableTiming,
    this.toolsUsed = const [],
    this.transportType,
    this.transportTypeLabel,
    this.vehicleMake,
    this.vehicleModel,
    this.vehicleLabel,
    this.passengerCapacity,
    this.cargoSize,
    this.capacityDisplay,
    this.features = const [],
    this.useLiveLocation = false,
    this.jobType,
    this.salaryType,
    this.salaryMin,
    this.salaryMax,
    this.skillsRequired = const [],
    this.experienceRequired,
    this.educationRequired,
    this.vacancies,
    this.isRemote = false,
    this.expertiseLevel,
    this.rateType,
    this.rateMin,
    this.rateMax,
    this.portfolioUrl,
    this.businessName,
    this.businessType,
    this.industry,
    this.email,
    this.workingHours,
    this.workingHoursDisplay,
    this.socialLinks = const {},
    this.businessVerified = false,
    this.itemsCount = 0,
    this.postsCount = 0,
    this.latestPost,
    this.featuredItem,
    this.businessItems = const [],
    this.businessPosts = const [],
  });

  CardType get resolvedCardType =>
      CardType.tryParse(cardTypeId) ??
      CardType.tryParse(cardType) ??
      CardType.tryParse(category?.type) ??
      CardType.liveWork;

  int get resolvedCardTypeInt => resolvedCardType.typeId;
  String get canonicalCardTypeSlug => resolvedCardType.apiSlug;

  List<String> get displayTags {
    if (skills.isNotEmpty) return skills;
    if (toolsUsed.isNotEmpty) return toolsUsed;
    if (skillsRequired.isNotEmpty) return skillsRequired;
    if (features.isNotEmpty) return features;
    return tags;
  }

  String get jobTypeDisplay {
    final norm = (jobType ?? '').trim().toLowerCase().replaceAll('-', '_').replaceAll(' ', '_');
    return switch (norm) {
      'full_time' => 'Full-Time',
      'part_time' => 'Part-Time',
      'contract' => 'Contract',
      'freelance' => 'Freelance',
      'internship' => 'Internship',
      _ => (jobType != null && jobType!.isNotEmpty) ? jobType! : 'Full-Time',
    };
  }

  String getTrJobTypeDisplay(BuildContext context) {
    final norm = (jobType ?? '').trim().toLowerCase().replaceAll('-', '_').replaceAll(' ', '_');
    return switch (norm) {
      'full_time' => context.tr('full_time'),
      'part_time' => context.tr('part_time'),
      'contract' => context.tr('contract_label'),
      'freelance' => context.tr('freelance_label'),
      'internship' => context.tr('internship_label'),
      _ => (jobType != null && jobType!.isNotEmpty) ? jobType! : context.tr('full_time'),
    };
  }

  String get expertiseLevelDisplay {
    final norm = (expertiseLevel ?? '').trim().toLowerCase();
    return switch (norm) {
      'junior' => 'Junior (1-2 yrs)',
      'mid' => 'Mid-Level (3-5 yrs)',
      'senior' => 'Senior (5-8 yrs)',
      'expert' => 'Expert (8+ yrs)',
      _ => (expertiseLevel != null && expertiseLevel!.isNotEmpty) ? expertiseLevel! : 'Mid-Level',
    };
  }

  String getTrExpertiseLevelDisplay(BuildContext context) {
    final norm = (expertiseLevel ?? '').trim().toLowerCase();
    return switch (norm) {
      'junior' => context.tr('junior_range'),
      'mid' => context.tr('mid_range'),
      'senior' => context.tr('senior_range'),
      'expert' => context.tr('expert_range'),
      _ => (expertiseLevel != null && expertiseLevel!.isNotEmpty) ? expertiseLevel! : context.tr('mid_level'),
    };
  }

  bool get isTransportCargo =>
      (transportType ?? '').trim().toLowerCase() == 'cargo';

  String get displayVehicleLabel {
    if (vehicleLabel != null && vehicleLabel!.isNotEmpty) return vehicleLabel!;
    final parts = [
      if (vehicleMake != null && vehicleMake!.trim().isNotEmpty) vehicleMake!.trim(),
      if (vehicleModel != null && vehicleModel!.trim().isNotEmpty) vehicleModel!.trim(),
    ];
    return parts.join(' ');
  }

  String get displayCapacity {
    if (capacityDisplay != null && capacityDisplay!.isNotEmpty) return capacityDisplay!;
    if (isTransportCargo) {
      return (cargoSize != null && cargoSize!.isNotEmpty) ? cargoSize! : 'Cargo';
    }
    if (passengerCapacity != null && passengerCapacity! > 0) {
      return '$passengerCapacity Seats';
    }
    return 'Passenger';
  }

  String getTrDisplayCapacity(BuildContext context) {
    if (isTransportCargo) {
      if (capacityDisplay != null && capacityDisplay!.isNotEmpty) return capacityDisplay!;
      return (cargoSize != null && cargoSize!.isNotEmpty) ? cargoSize! : context.tr('cargo');
    }
    if (passengerCapacity != null && passengerCapacity! > 0) {
      return context.trParams('seats_count', {'count': '$passengerCapacity'});
    }
    if (capacityDisplay != null && capacityDisplay!.isNotEmpty) {
      final m = RegExp(r'^(\d+)\s*seats?$', caseSensitive: false).firstMatch(capacityDisplay!.trim());
      if (m != null) {
        return context.trParams('seats_count', {'count': m.group(1)!});
      }
      return capacityDisplay!;
    }
    return context.tr('passenger');
  }

  bool get isExpired {
    if (status == 3 || isExpiredFlag) return true;
    if (expiresAt != null) {
      final dt = DateTime.tryParse(expiresAt!);
      if (dt != null && !DateTime.now().isBefore(dt)) return true;
    }
    return false;
  }

  bool get isActive => status == 1 && !isExpired;
  bool get isPaused => status == 2 && !isExpired;
  bool get isVisiblePublicly => status == 1 && !isExpired;

  String get statusLabel {
    if (isExpired) return 'Expired';
    if (isPaused) return 'Paused';
    return 'Active';
  }

  String getTrStatusLabel(BuildContext context) {
    if (isExpired) return context.tr('expired');
    if (isPaused) return context.tr('paused');
    return context.tr('active');
  }

  String getTrFormattedExpiresIn(BuildContext context, {bool shortOnly = false}) {
    if (isExpired) return context.tr('expired');
    DateTime? expDate;
    if (expiresAt != null) {
      expDate = DateTime.tryParse(expiresAt!);
    }
    if (expDate == null && (updatedAt != null || createdAt != null)) {
      final base = DateTime.tryParse(updatedAt ?? createdAt!);
      if (base != null) {
        expDate = expiryDays != null && expiryDays! > 0
            ? base.add(Duration(days: expiryDays!))
            : base.add(Duration(hours: (expiryHours != null && expiryHours! > 0) ? expiryHours!.clamp(1, 24) : 24));
      }
    }
    final String timeStr;
    if (expDate != null) {
      final diff = expDate.difference(DateTime.now());
      if (diff.isNegative || diff.inSeconds <= 0) {
        return context.tr('expired');
      } else if (diff.inDays >= 365) {
        timeStr = '1y';
      } else if (diff.inDays >= 1) {
        timeStr = '${diff.inDays}d';
      } else if (diff.inHours > 0) {
        timeStr = '${diff.inHours}${context.tr('hours_short')} ${diff.inMinutes % 60}${context.tr('mins_short')}';
      } else if (diff.inMinutes > 0) {
        timeStr = '${diff.inMinutes}${context.tr('mins_short')}';
      } else {
        timeStr = context.tr('less_than_1m');
      }
    } else {
      final fallbackH = (expiryHours != null && expiryHours! > 0) ? expiryHours!.clamp(1, 24) : 24;
      timeStr = '$fallbackH${context.tr('hours_short')}';
    }
    if (shortOnly) return timeStr;
    return context.trParams('expires_in_time', {'time': timeStr});
  }

  String getTrFormattedLastSeen(BuildContext context) {
    return translateLastSeenHuman(context, user?.lastSeenHuman);
  }

  String get formattedExpiresIn {
    if (isExpired) return 'Expired';
    DateTime? expDate;
    if (expiresAt != null) {
      expDate = DateTime.tryParse(expiresAt!);
    }
    if (expDate == null && (updatedAt != null || createdAt != null)) {
      final base = DateTime.tryParse(updatedAt ?? createdAt!);
      if (base != null) {
        expDate = expiryDays != null && expiryDays! > 0
            ? base.add(Duration(days: expiryDays!))
            : base.add(Duration(hours: (expiryHours != null && expiryHours! > 0) ? expiryHours!.clamp(1, 24) : 24));
      }
    }
    if (expDate != null) {
      final diff = expDate.difference(DateTime.now());
      if (diff.isNegative || diff.inSeconds <= 0) return 'Expired';
      if (diff.inDays >= 365) return 'Expires in 1 year';
      if (diff.inDays >= 1) return 'Expires in ${diff.inDays}d';
      if (diff.inHours > 0) {
        return 'Expires in ${diff.inHours}h ${diff.inMinutes % 60}m';
      } else if (diff.inMinutes > 0) {
        return 'Expires in ${diff.inMinutes}m';
      } else {
        return 'Expires in < 1m';
      }
    }
    final fallbackH = (expiryHours != null && expiryHours! > 0) ? expiryHours!.clamp(1, 24) : 24;
    return 'Expires in ${fallbackH}h';
  }

  String get formattedTimeAgo => formatTimeAgoString(updatedAt ?? createdAt);

  String get formattedLastSeen {
    if (user?.lastSeenHuman != null && user!.lastSeenHuman!.isNotEmpty) {
      final raw = user!.lastSeenHuman!;
      return raw
          .replaceAll('Last seen ', '')
          .replaceAll('seen ', '')
          .replaceAll('Last ', '')
          .trim();
    }
    return 'Offline';
  }

  String get formattedPrice {
    final cType = resolvedCardType;
    if (cType == CardType.job) {
      final st = (salaryType ?? priceType ?? '').toLowerCase();
      if (st == 'negotiable') return 'Negotiable';
      final minVal = salaryMin ?? price;
      final maxVal = salaryMax;
      if (minVal != null && minVal > 0 && maxVal != null && maxVal > 0) {
        return '₹${_fmtNum(minVal)} – ₹${_fmtNum(maxVal)} / mo';
      }
      if (minVal != null && minVal > 0) {
        return '₹${_fmtNum(minVal)} / mo';
      }
      return 'Competitive';
    }
    if (cType == CardType.freelancer) {
      final rt = (rateType ?? priceType ?? '').toLowerCase();
      if (rt == 'negotiable') return 'Negotiable';
      final minVal = rateMin ?? price;
      final maxVal = rateMax;
      final suffix = rt == 'hourly' ? '/hr' : '';
      if (minVal != null && minVal > 0 && maxVal != null && maxVal > 0) {
        return '₹${_fmtNum(minVal)} – ₹${_fmtNum(maxVal)}$suffix';
      }
      if (minVal != null && minVal > 0) {
        return '₹${_fmtNum(minVal)}${suffix.isNotEmpty ? suffix : ' Fixed'}';
      }
      return 'Negotiable';
    }
    if (cType == CardType.business) {
      return category?.name ?? businessType ?? industry ?? 'Local Store';
    }
    if (cType == CardType.transport) {
      final pt = (priceType ?? '').toLowerCase();
      if (pt == 'negotiable' || price == null || price == 0) {
        return 'Negotiable';
      }
      final unitLabel = switch (pt) {
        'per_km' => '/ km',
        'per_hour' => '/ hr',
        'per_day' => '/ day',
        'fixed_trip' => '/ trip',
        _ => (priceUnit != null && priceUnit!.isNotEmpty) ? '/ $priceUnit' : '',
      };
      return '₹${_fmtNum(price!)} $unitLabel'.trim();
    }

    if (price == null || price == 0) {
      if (priceType != null && priceType!.isNotEmpty && priceType!.toLowerCase() != 'fixed') {
        return priceType!.toUpperCase();
      }
      return 'Negotiable';
    }
    final pStr = _fmtNum(price!);
    return '$currency $pStr${priceUnit != null && priceUnit!.isNotEmpty ? ' / $priceUnit' : ''}';
  }

  static String _fmtNum(double v) =>
      v % 1 == 0 ? v.toInt().toString() : v.toStringAsFixed(0);

  String getTrFormattedPrice(BuildContext context) {
    final cType = resolvedCardType;
    if (cType == CardType.job) {
      final st = (salaryType ?? priceType ?? '').toLowerCase();
      if (st == 'negotiable') return context.tr('negotiable');
      final minVal = salaryMin ?? price;
      final maxVal = salaryMax;
      final mo = context.tr('per_month_short');
      if (minVal != null && minVal > 0 && maxVal != null && maxVal > 0) {
        return '₹${_fmtNum(minVal)} – ₹${_fmtNum(maxVal)} $mo';
      }
      if (minVal != null && minVal > 0) {
        return '₹${_fmtNum(minVal)} $mo';
      }
      return context.tr('competitive');
    }
    if (cType == CardType.freelancer) {
      final rt = (rateType ?? priceType ?? '').toLowerCase();
      if (rt == 'negotiable') return context.tr('negotiable');
      final minVal = rateMin ?? price;
      final maxVal = rateMax;
      final suffix = rt == 'hourly'
          ? (AppLanguage.currentCode == 'en' ? '/hr' : ' ${context.tr('per_hour')}')
          : '';
      if (minVal != null && minVal > 0 && maxVal != null && maxVal > 0) {
        return '₹${_fmtNum(minVal)} – ₹${_fmtNum(maxVal)}$suffix';
      }
      if (minVal != null && minVal > 0) {
        return '₹${_fmtNum(minVal)}${suffix.isNotEmpty ? suffix : context.tr('fixed_suffix')}';
      }
      return context.tr('negotiable');
    }
    if (cType == CardType.business) {
      return category?.trName(context) ?? businessType ?? industry ?? context.tr('local_store');
    }
    if (cType == CardType.transport) {
      final pt = (priceType ?? '').toLowerCase();
      if (pt == 'negotiable' || price == null || price == 0) {
        return context.tr('negotiable');
      }
      final unitLabel = switch (pt) {
        'per_km' => context.tr('per_km'),
        'per_hour' => context.tr('per_hour'),
        'per_day' => context.tr('per_day'),
        'fixed_trip' => context.tr('per_trip'),
        _ => (priceUnit != null && priceUnit!.isNotEmpty)
            ? '/ ${AppLanguage.translateServiceUnit(priceUnit!)}'
            : '',
      };
      return '₹${_fmtNum(price!)} $unitLabel'.trim();
    }
    if (price == null || price == 0) {
      if (priceType != null && priceType!.isNotEmpty && priceType!.toLowerCase() != 'fixed') {
        final pt = priceType!.toLowerCase();
        if (pt.contains('negotiable')) return context.tr('negotiable');
        if (pt.contains('hour')) return context.tr('per_hour');
        if (pt.contains('day')) return context.tr('per_day');
        return priceType!.toUpperCase();
      }
      return context.tr('negotiable');
    }
    final pStr = price! % 1 == 0 ? price!.toInt().toString() : price!.toStringAsFixed(2);
    final pUnit = priceUnit?.toLowerCase() ?? '';
    String unitSuffix = '';
    if (pUnit.contains('hour') || pUnit.contains('hr')) {
      unitSuffix = ' ${context.tr('per_hour')}';
    } else if (pUnit.contains('day')) {
      unitSuffix = ' ${context.tr('per_day')}';
    } else if (priceUnit != null && priceUnit!.isNotEmpty) {
      unitSuffix = ' / ${AppLanguage.translateServiceUnit(priceUnit!)}';
    }
    return '$currency $pStr$unitSuffix';
  }

  String getFormattedDistance([double? userLat, double? userLng]) {
    final curLat = userLat ?? PresenceService.currentLatitude;
    final curLng = userLng ?? PresenceService.currentLongitude;

    final targetLat = latitude ?? user?.latitude;
    final targetLng = longitude ?? user?.longitude;

    double? km = distanceKm;

    if ((km == null || km == 0) && curLat != 0 && curLng != 0 && targetLat != null && targetLng != null && targetLat != 0 && targetLng != 0) {
      km = calculateDistanceKm(
        lat1: curLat,
        lon1: curLng,
        lat2: targetLat,
        lon2: targetLng,
      );
    }

    if (km != null && km > 0) {
      if (km < 1.0) {
        return '${(km * 1000).round()} m away';
      }
      return '${km.toStringAsFixed(1)} km away';
    }

    final locStr = location ?? user?.location;
    return (locStr != null && locStr.isNotEmpty) ? locStr : 'Nearby';
  }

  String getTrLocationSummary(BuildContext context, [double? curLat, double? curLng]) {
    if (isLocationHidden) {
      return context.tr('location_hidden');
    }
    final baseLoc = location ?? user?.location ?? PresenceService.currentPlaceName;
    final dist = getTrFormattedDistance(context, curLat, curLng);
    return '$baseLoc • $dist';
  }

  bool get isLocationHidden =>
      (user != null && !user!.showLocation) ||
      (location != null && location!.trim().toLowerCase() == 'location hidden');

  String getTrFormattedDistance(BuildContext context, [double? userLat, double? userLng]) {
    if (isLocationHidden) {
      return context.tr('location_hidden');
    }
    final curLat = userLat ?? PresenceService.currentLatitude;
    final curLng = userLng ?? PresenceService.currentLongitude;

    final targetLat = latitude ?? user?.latitude;
    final targetLng = longitude ?? user?.longitude;

    double? km = distanceKm;

    if ((km == null || km == 0) && curLat != 0 && curLng != 0 && targetLat != null && targetLng != null && targetLat != 0 && targetLng != 0) {
      km = calculateDistanceKm(
        lat1: curLat,
        lon1: curLng,
        lat2: targetLat,
        lon2: targetLng,
      );
    }

    if (km != null && km > 0) {
      if (km < 1.0) {
        return '${(km * 1000).round()} ${context.tr('meters_away')}';
      }
      return '${km.toStringAsFixed(1)} ${context.tr('km_away')}';
    }

    final locStr = location ?? user?.location;
    return (locStr != null && locStr.isNotEmpty) ? locStr : context.tr('near_you');
  }

  String getTrFormattedTimeAgo(BuildContext context) {
    final rawDateStr = updatedAt ?? createdAt;
    if (rawDateStr == null || rawDateStr.isEmpty) return context.tr('just_now');

    try {
      final dt = DateTime.parse(rawDateStr).toLocal();
      final diff = DateTime.now().difference(dt);

      if (diff.inSeconds < 60) {
        return context.tr('just_now');
      } else if (diff.inMinutes < 60) {
        return '${diff.inMinutes} ${context.tr('mins_ago')}';
      } else if (diff.inHours < 24) {
        return '${diff.inHours} ${context.tr('hours_ago')}';
      } else if (diff.inDays < 30) {
        return '${diff.inDays} ${context.tr('days_ago')}';
      } else {
        return '${(diff.inDays / 30).floor()} ${context.tr('months_ago')}';
      }
    } catch (_) {
      final str = rawDateStr.toLowerCase().trim();
      if (str.contains('min') || str.contains('m ago')) {
        final num = RegExp(r'\d+').stringMatch(str) ?? '1';
        return '$num ${context.tr('mins_ago')}';
      }
      if (str.contains('hour') || str.contains('h ago')) {
        final num = RegExp(r'\d+').stringMatch(str) ?? '1';
        return '$num ${context.tr('hours_ago')}';
      }
      if (str.contains('day') || str.contains('d ago')) {
        final num = RegExp(r'\d+').stringMatch(str) ?? '1';
        return '$num ${context.tr('days_ago')}';
      }
      if (str.contains('month') || str.contains('mo ago')) {
        final num = RegExp(r'\d+').stringMatch(str) ?? '1';
        return '$num ${context.tr('months_ago')}';
      }
      return str;
    }
  }

  String get formattedDistance => getFormattedDistance();

  /// Formatted string describing user location
  String getUserWhereIs([double? userLat, double? userLng]) {
    final loc = location ?? user?.location ?? PresenceService.currentPlaceName;
    final dist = getFormattedDistance(userLat, userLng);
    return '$loc • $dist';
  }

  factory LiveWorkCardModel.fromJson(Map<String, dynamic> json) {
    // Extract media URLs
    List<String> mediaUrls = [];
    List<Map<String, dynamic>> parsedRawMedias = [];
    dynamic rawMedia = json['medias'] ??
        json['media'] ??
        json['images'] ??
        json['photos'] ??
        json['user_media'] ??
        json['card_media'] ??
        json['card_images'] ??
        json['media_urls'] ??
        json['gallery'] ??
        json['attachments'];

    if (rawMedia is List) {
      for (final m in rawMedia) {
        if (m is Map) {
          final id = m['id'];
          final url = m['file_url'] ??
              m['original_url'] ??
              m['full_url'] ??
              m['url'] ??
              m['preview_url'] ??
              m['media_url'] ??
              m['path'] ??
              m['image_url'] ??
              m['file_path'] ??
              m['src'] ??
              m['file'];
          if (url != null && url.toString().isNotEmpty) {
            final fixed = ApiConfig.fixImageUrl(url.toString());
            if (!mediaUrls.contains(fixed)) mediaUrls.add(fixed);
            parsedRawMedias.add({'id': id, 'url': fixed});
          }
        } else if (m != null && m.toString().isNotEmpty) {
          final fixed = ApiConfig.fixImageUrl(m.toString());
          if (!mediaUrls.contains(fixed)) mediaUrls.add(fixed);
          parsedRawMedias.add({'id': null, 'url': fixed});
        }
      }
    } else if (rawMedia is Map) {
      final id = rawMedia['id'];
      final url = rawMedia['file_url'] ??
          rawMedia['original_url'] ??
          rawMedia['full_url'] ??
          rawMedia['url'] ??
          rawMedia['media_url'] ??
          rawMedia['path'] ??
          rawMedia['image_url'] ??
          rawMedia['file_path'] ??
          rawMedia['src'];
      if (url != null && url.toString().isNotEmpty) {
        final fixed = ApiConfig.fixImageUrl(url.toString());
        if (!mediaUrls.contains(fixed)) mediaUrls.add(fixed);
        parsedRawMedias.add({'id': id, 'url': fixed});
      }
    }

    dynamic rawThumb = json['thumbnail_url'] ??
        json['thumbnail'] ??
        json['image_url'] ??
        json['image'] ??
        json['cover_image'] ??
        json['cover'] ??
        json['file_path'] ??
        json['file_url'];

    if (rawThumb is Map) {
      rawThumb = rawThumb['file_url'] ??
          rawThumb['original_url'] ??
          rawThumb['url'] ??
          rawThumb['media_url'] ??
          rawThumb['path'] ??
          rawThumb['image_url'];
    }

    if (rawThumb != null && rawThumb.toString().isNotEmpty) {
      final fixedThumb = ApiConfig.fixImageUrl(rawThumb.toString());
      if (!mediaUrls.contains(fixedThumb)) {
        mediaUrls.insert(0, fixedThumb);
      }
    }

    // Extract reviews from card or card owner user
    List<CardReviewModel> reviewList = [];
    final rawCardReviews = json['reviews'] ?? json['latest_reviews'];
    if (rawCardReviews is List && rawCardReviews.isNotEmpty) {
      for (final r in rawCardReviews) {
        if (r is Map<String, dynamic>) {
          reviewList.add(CardReviewModel.fromJson(r));
        }
      }
    }

    final userMap = json['user'] as Map<String, dynamic>?;
    if (reviewList.isEmpty && userMap != null && userMap['reviews'] is List) {
      for (final r in userMap['reviews']) {
        if (r is Map<String, dynamic>) {
          reviewList.add(CardReviewModel.fromJson(r));
        }
      }
    }

    double computedRating = json['rating'] != null ? (json['rating'] as num).toDouble() : 0.0;
    int computedReviewsCount = json['reviews_count'] is int
        ? json['reviews_count']
        : int.tryParse(json['reviews_count']?.toString() ?? '0') ?? 0;

    if (reviewList.isNotEmpty) {
      final double totalRating = reviewList.fold(0.0, (sum, r) => sum + r.rating);
      computedRating = double.parse((totalRating / reviewList.length).toStringAsFixed(1));
      if (computedReviewsCount < reviewList.length) {
        computedReviewsCount = reviewList.length;
      }
    } else if (computedReviewsCount <= 0) {
      computedRating = 0.0;
    }

    List<String> parseStringList(dynamic raw) {
      if (raw is List) {
        return raw.map((e) => e.toString().trim()).where((e) => e.isNotEmpty).toList();
      }
      if (raw is String && raw.trim().isNotEmpty) {
        return raw.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
      }
      return [];
    }

    double? parseDoubleVal(dynamic v) {
      if (v == null) return null;
      if (v is num) return v.toDouble();
      return double.tryParse(v.toString());
    }

    int? parseIntVal(dynamic v) {
      if (v == null) return null;
      if (v is int) return v;
      if (v is num) return v.toInt();
      return int.tryParse(v.toString());
    }

    final parsedSkills = parseStringList(json['skills']);
    final parsedTools = parseStringList(json['tools_used']);
    final parsedJobSkills = parseStringList(json['skills_required']);
    final parsedFeatures = parseStringList(json['features']);
    List<String> parsedTags = parseStringList(json['tags']);
    if (parsedTags.isEmpty) {
      parsedTags = [
        ...parsedSkills,
        ...parsedTools,
        ...parsedJobSkills,
        ...parsedFeatures,
      ];
    }

    final Map<String, String> parsedSocialLinks = {};
    if (json['social_links'] is Map) {
      (json['social_links'] as Map).forEach((k, v) {
        final str = v?.toString().trim() ?? '';
        if (str.isNotEmpty && str.toLowerCase() != 'null') {
          parsedSocialLinks[k.toString()] = str;
        }
      });
    }

    final List<BusinessItemModel> parsedBizItems = [];
    if (json['items'] is List) {
      for (final it in (json['items'] as List)) {
        if (it is Map<String, dynamic>) {
          parsedBizItems.add(BusinessItemModel.fromJson(it));
        } else if (it is Map) {
          parsedBizItems.add(BusinessItemModel.fromJson(Map<String, dynamic>.from(it)));
        }
      }
    }

    final List<BusinessPostModel> parsedBizPosts = [];
    if (json['posts'] is List) {
      for (final p in (json['posts'] as List)) {
        if (p is Map<String, dynamic>) {
          parsedBizPosts.add(BusinessPostModel.fromJson(p));
        } else if (p is Map) {
          parsedBizPosts.add(BusinessPostModel.fromJson(Map<String, dynamic>.from(p)));
        }
      }
    }

    final BusinessPostModel? parsedLatestPost = json['latest_post'] is Map
        ? BusinessPostModel.fromJson(Map<String, dynamic>.from(json['latest_post'] as Map))
        : (parsedBizPosts.isNotEmpty ? parsedBizPosts.first : null);
    final BusinessItemModel? parsedFeaturedItem = json['featured_item'] is Map
        ? BusinessItemModel.fromJson(Map<String, dynamic>.from(json['featured_item'] as Map))
        : (parsedBizItems.isNotEmpty ? parsedBizItems.first : null);

    final String? rawExpiresAt = json['expires_at']?.toString();
    final bool rawIsExpiredFlag = json['is_expired'] == true || json['is_expired'] == 1;
    final int? parsedExpiryHours = parseIntVal(json['expiry_hours']);
    final int? parsedExpiryDays = parseIntVal(json['expiry_days']);
    final String? rawAvailability = json['availability']?.toString() ?? json['expiry_time']?.toString();
    final String? rawCardType = json['card_type']?.toString() ?? json['type']?.toString();
    final int? parsedCardTypeId = parseIntVal(json['card_type_id']);

    int parseStatus(dynamic rawStatus) {
      if (rawStatus is int) return rawStatus;
      if (rawStatus == null) return 1;
      final str = rawStatus.toString().trim().toLowerCase();
      if (str == '1' || str == 'active' || str == 'published') return 1;
      if (str == '2' || str == 'paused' || str == 'inactive') return 2;
      if (str == '3' || str == 'expired') return 3;
      if (str == '0' || str == 'draft') return 0;
      return int.tryParse(str) ?? 1;
    }

    final parsedUser = json['user'] != null && json['user'] is Map<String, dynamic>
        ? UserModel.fromJson(json['user'])
        : null;

    double? parseCoord(dynamic val) {
      if (val == null) return null;
      if (val is num) return val.toDouble() != 0 ? val.toDouble() : null;
      if (val is String) {
        final d = double.tryParse(val);
        return d != null && d != 0 ? d : null;
      }
      return null;
    }

    final double? cardLat = parseCoord(json['latitude']) ?? parseCoord(json['lat']) ?? parsedUser?.latitude;
    final double? cardLng = parseCoord(json['longitude']) ?? parseCoord(json['lng']) ?? parsedUser?.longitude;
    final String? cardLocation = json['location']?.toString() ?? parsedUser?.location;

    final rawTitle = json['title']?.toString() ??
        json['business_name']?.toString() ??
        AppLanguage.trCode('live_work');

    return LiveWorkCardModel(
      id: json['id'] is int ? json['id'] : int.parse(json['id'].toString()),
      title: rawTitle,
      description: json['description']?.toString(),
      price: parseDoubleVal(json['price']),
      priceType: json['price_type']?.toString(),
      priceUnit: json['price_unit']?.toString(),
      currency: json['currency']?.toString() ?? 'INR',
      location: cardLocation,
      serviceArea: json['service_area']?.toString(),
      latitude: cardLat,
      longitude: cardLng,
      distanceKm: parseDoubleVal(json['distance_km']),
      status: parseStatus(json['status'] ?? json['status_code'] ?? json['status_name']),
      viewsCount: parseIntVal(json['views_count']) ?? 0,
      rating: computedRating,
      reviewsCount: computedReviewsCount,
      cardReviewsCount: parseIntVal(json['card_reviews_count']) ?? reviewList.length,
      thumbnailUrl: rawThumb != null ? ApiConfig.fixImageUrl(rawThumb.toString()) : null,
      images: mediaUrls,
      rawMedias: parsedRawMedias,
      reviews: reviewList,
      tags: parsedTags,
      expiresAt: rawExpiresAt,
      isExpiredFlag: rawIsExpiredFlag,
      expiryHours: parsedExpiryHours,
      expiryDays: parsedExpiryDays,
      expiryText: json['expiry_text']?.toString(),
      availability: rawAvailability,
      cardType: rawCardType,
      cardTypeId: parsedCardTypeId,
      category: json['category'] != null && json['category'] is Map<String, dynamic>
          ? CategoryModel.fromJson(json['category'])
          : null,
      user: parsedUser,
      isFavorite: json['is_favorite'] == true || json['is_favorite'] == 1,
      isOwnCard: json['is_own_card'] == true || json['is_own_card'] == 1,
      createdAt: json['created_at']?.toString(),
      updatedAt: json['updated_at']?.toString(),
      locationUpdatedAt: json['location_updated_at']?.toString(),
      workType: json['work_type']?.toString(),
      experienceYears: parseIntVal(json['experience_years']),
      isUrgent: json['is_urgent'] == true || json['is_urgent'] == 1,
      skills: parsedSkills,
      availableFromDay: json['available_from_day']?.toString(),
      availableToDay: json['available_to_day']?.toString(),
      availableFromTime: json['available_from_time']?.toString(),
      availableToTime: json['available_to_time']?.toString(),
      availableDays: json['available_days']?.toString(),
      availableTiming: json['available_timing']?.toString(),
      toolsUsed: parsedTools,
      transportType: json['transport_type']?.toString(),
      transportTypeLabel: json['transport_type_label']?.toString(),
      vehicleMake: json['vehicle_make']?.toString(),
      vehicleModel: json['vehicle_model']?.toString(),
      vehicleLabel: json['vehicle_label']?.toString(),
      passengerCapacity: parseIntVal(json['passenger_capacity']),
      cargoSize: json['cargo_size']?.toString(),
      capacityDisplay: json['capacity_display']?.toString(),
      features: parsedFeatures,
      useLiveLocation: json['use_live_location'] == true || json['use_live_location'] == 1,
      jobType: json['job_type']?.toString(),
      salaryType: json['salary_type']?.toString(),
      salaryMin: parseDoubleVal(json['salary_min']),
      salaryMax: parseDoubleVal(json['salary_max']),
      skillsRequired: parsedJobSkills,
      experienceRequired: json['experience_required']?.toString(),
      educationRequired: json['education_required']?.toString(),
      vacancies: parseIntVal(json['vacancies']),
      isRemote: json['is_remote'] == true || json['is_remote'] == 1,
      expertiseLevel: json['expertise_level']?.toString(),
      rateType: json['rate_type']?.toString(),
      rateMin: parseDoubleVal(json['rate_min']),
      rateMax: parseDoubleVal(json['rate_max']),
      portfolioUrl: json['portfolio_url']?.toString(),
      businessName: json['business_name']?.toString(),
      businessType: json['business_type']?.toString(),
      industry: json['industry']?.toString(),
      email: json['email']?.toString(),
      workingHours: json['working_hours'] is Map
          ? Map<String, dynamic>.from(json['working_hours'] as Map)
          : null,
      workingHoursDisplay: json['working_hours_display']?.toString(),
      socialLinks: parsedSocialLinks,
      businessVerified: json['business_verified'] == true || json['business_verified'] == 1,
      itemsCount: parseIntVal(json['items_count']) ?? parsedBizItems.length,
      postsCount: parseIntVal(json['posts_count']) ?? parsedBizPosts.length,
      latestPost: parsedLatestPost,
      featuredItem: parsedFeaturedItem,
      businessItems: parsedBizItems,
      businessPosts: parsedBizPosts,
    );
  }
}
