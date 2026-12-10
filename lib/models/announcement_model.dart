import 'package:flutter/material.dart';

class AnnouncementModel {
  final int id;
  final String title;
  final String message;
  final String type;
  final String typeLabel;
  final String badgeLabel;
  final String okButtonText;
  final String? actionLabel;
  final String? actionUrl;
  final bool isDismissible;
  final int priority;
  final int version;

  AnnouncementModel({
    required this.id,
    required this.title,
    required this.message,
    required this.type,
    required this.typeLabel,
    required this.badgeLabel,
    required this.okButtonText,
    this.actionLabel,
    this.actionUrl,
    this.isDismissible = false,
    this.priority = 0,
    this.version = 1,
  });

  factory AnnouncementModel.fromJson(Map<String, dynamic> json) {
    final rawType = (json['type']?.toString() ?? 'announcement').trim().toLowerCase();
    final rawOk = (json['ok_button_text']?.toString() ?? '').trim();
    final rawActionLabel = json['action_label']?.toString().trim();
    final rawActionUrl = json['action_url']?.toString().trim();

    return AnnouncementModel(
      id: _parseInt(json['id']),
      title: (json['title']?.toString() ?? '').trim(),
      message: (json['message']?.toString() ?? '').trim(),
      type: rawType.isNotEmpty ? rawType : 'announcement',
      typeLabel: (json['type_label']?.toString() ?? 'Announcement').trim(),
      badgeLabel: (json['badge_label']?.toString() ?? '').trim(),
      okButtonText: rawOk.isNotEmpty ? rawOk : 'OK',
      actionLabel: (rawActionLabel != null && rawActionLabel.isNotEmpty) ? rawActionLabel : null,
      actionUrl: (rawActionUrl != null && rawActionUrl.isNotEmpty) ? rawActionUrl : null,
      isDismissible: json['is_dismissible'] == true || json['is_dismissible'] == 1,
      priority: _parseInt(json['priority']),
      version: _parseInt(json['version'], fallback: 1),
    );
  }

  static int _parseInt(dynamic val, {int fallback = 0}) {
    if (val is int) return val;
    if (val is num) return val.toInt();
    return int.tryParse(val?.toString() ?? '') ?? fallback;
  }

  String get displayBadge => badgeLabel.isNotEmpty ? badgeLabel : typeLabel;

  Color get accentColor {
    switch (type) {
      case 'warning':
        return const Color(0xFFD97706);
      case 'important_update':
        return const Color(0xFF2563EB);
      case 'maintenance':
        return const Color(0xFFDC2626);
      case 'announcement':
      default:
        return const Color(0xFF009668);
    }
  }

  Color get secondaryAccentColor {
    switch (type) {
      case 'warning':
        return const Color(0xFF92400E);
      case 'important_update':
        return const Color(0xFF1E3A8A);
      case 'maintenance':
        return const Color(0xFF7F1D1D);
      case 'announcement':
      default:
        return const Color(0xFF064E3B);
    }
  }

  IconData get iconData {
    switch (type) {
      case 'warning':
        return Icons.warning_amber_rounded;
      case 'important_update':
        return Icons.rocket_launch_rounded;
      case 'maintenance':
        return Icons.build_circle_rounded;
      case 'announcement':
      default:
        return Icons.campaign_rounded;
    }
  }
}
