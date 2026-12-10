import '../core/api_config.dart';
import '../core/app_language.dart';
import 'package:flutter/widgets.dart';

class CategoryModel {
  static const int typeGeneral = 0;
  static const int typeLiveWork = 1;
  static const int typeService = 2;
  static const int typeJob = 3;
  static const int typeFreelancer = 4;
  static const int typeBusiness = 5;
  static const int typeTransport = 6;

  final int id;
  final String name;
  final String? type;
  final String? imageUrl;

  CategoryModel({
    required this.id,
    required this.name,
    this.type,
    this.imageUrl,
  });

  /// Returns whether this category belongs to [targetType] (e.g. [typeLiveWork]).
  bool matchesType(int targetType) {
    final raw = type?.trim().toLowerCase();
    if (raw == null || raw.isEmpty) return true;
    final numeric = int.tryParse(raw);
    if (numeric != null) return numeric == targetType;

    switch (targetType) {
      case typeLiveWork:
        return raw == 'live-work' || raw == 'live_work' || raw == 'live work';
      case typeService:
        return raw == 'service' || raw == 'services';
      case typeJob:
        return raw == 'job' || raw == 'jobs';
      case typeFreelancer:
        return raw == 'freelancer' || raw == 'freelancers';
      case typeBusiness:
        return raw == 'business' || raw == 'businesses';
      case typeTransport:
        return raw == 'transport' || raw == 'transports';
      case typeGeneral:
        return raw == 'general';
      default:
        return false;
    }
  }

  String trName(BuildContext context) => AppLanguage.translateCategoryName(name);

  factory CategoryModel.fromJson(Map<String, dynamic> json) {
    final rawImg = json['image_url']?.toString();

    return CategoryModel(
      id: json['id'] is int ? json['id'] : int.parse(json['id'].toString()),
      name: json['name'] ?? '',
      type: json['type']?.toString(),
      imageUrl: rawImg != null ? ApiConfig.fixImageUrl(rawImg) : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'type': type,
      'image_url': imageUrl,
    };
  }
}
