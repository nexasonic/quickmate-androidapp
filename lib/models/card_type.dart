import 'package:flutter/material.dart';
import '../core/app_language.dart';

/// Canonical card types across the QuickMate platform.
///
/// Order mirrors mobile priority: Live Work first, followed by Services,
/// Transport, Jobs, Freelancers, and Businesses.
enum CardType {
  liveWork(
    typeId: 1,
    apiSlug: 'live-work',
    snakeSlug: 'live_work',
    browsePath: '/cards/live-works',
    homeKey: 'live_works',
    accentColor: Color(0xFF2D7A6F),
    lightBgColor: Color(0xFFE8F5F3),
    icon: Icons.bolt_rounded,
    defaultLabel: 'Live Work',
    defaultPluralLabel: 'Live Works',
    labelKey: 'live_work',
    pluralLabelKey: 'live_works',
    maxExpiryDays: null,
  ),
  service(
    typeId: 2,
    apiSlug: 'service',
    snakeSlug: 'service',
    browsePath: '/cards/services',
    homeKey: 'services',
    accentColor: Color(0xFFE8441A),
    lightBgColor: Color(0xFFFEF0EC),
    icon: Icons.build_rounded,
    defaultLabel: 'Service',
    defaultPluralLabel: 'Services',
    labelKey: 'service',
    pluralLabelKey: 'services',
    maxExpiryDays: 30,
  ),
  transport(
    typeId: 6,
    apiSlug: 'transport',
    snakeSlug: 'transport',
    browsePath: '/cards/transport',
    homeKey: 'transports',
    accentColor: Color(0xFF0891B2),
    lightBgColor: Color(0xFFECFEFF),
    icon: Icons.local_shipping_rounded,
    defaultLabel: 'Transport',
    defaultPluralLabel: 'Transport',
    labelKey: 'transport',
    pluralLabelKey: 'transport',
    maxExpiryDays: 30,
  ),
  job(
    typeId: 3,
    apiSlug: 'job',
    snakeSlug: 'job',
    browsePath: '/cards/jobs',
    homeKey: 'jobs',
    accentColor: Color(0xFF2563EB),
    lightBgColor: Color(0xFFEFF6FF),
    icon: Icons.work_rounded,
    defaultLabel: 'Job',
    defaultPluralLabel: 'Jobs',
    labelKey: 'job',
    pluralLabelKey: 'jobs',
    maxExpiryDays: 30,
  ),
  freelancer(
    typeId: 4,
    apiSlug: 'freelancer',
    snakeSlug: 'freelancer',
    browsePath: '/cards/freelancers',
    homeKey: 'freelancers',
    accentColor: Color(0xFF7C3AED),
    lightBgColor: Color(0xFFF5F3FF),
    icon: Icons.person_pin_rounded,
    defaultLabel: 'Freelancer',
    defaultPluralLabel: 'Freelancers',
    labelKey: 'freelancer',
    pluralLabelKey: 'freelancers',
    maxExpiryDays: 30,
  ),
  business(
    typeId: 5,
    apiSlug: 'business',
    snakeSlug: 'business',
    browsePath: '/cards/businesses',
    homeKey: 'businesses',
    accentColor: Color(0xFFD97706),
    lightBgColor: Color(0xFFFFFBEB),
    icon: Icons.storefront_rounded,
    defaultLabel: 'Business',
    defaultPluralLabel: 'Businesses',
    labelKey: 'business',
    pluralLabelKey: 'businesses',
    maxExpiryDays: 365,
  );

  const CardType({
    required this.typeId,
    required this.apiSlug,
    required this.snakeSlug,
    required this.browsePath,
    required this.homeKey,
    required this.accentColor,
    required this.lightBgColor,
    required this.icon,
    required this.defaultLabel,
    required this.defaultPluralLabel,
    required this.labelKey,
    required this.pluralLabelKey,
    required this.maxExpiryDays,
  });

  final int typeId;
  final String apiSlug;
  final String snakeSlug;
  final String browsePath;
  final String homeKey;
  final Color accentColor;
  final Color lightBgColor;
  final IconData icon;
  final String defaultLabel;
  final String defaultPluralLabel;
  final String labelKey;
  final String pluralLabelKey;
  final int? maxExpiryDays;

  bool get isLiveWork => this == CardType.liveWork;
  bool get isService => this == CardType.service;
  bool get isTransport => this == CardType.transport;
  bool get isJob => this == CardType.job;
  bool get isFreelancer => this == CardType.freelancer;
  bool get isBusiness => this == CardType.business;

  String trLabel(BuildContext context) => context.tr(labelKey);
  String trPluralLabel(BuildContext context) => context.tr(pluralLabelKey);

  static List<CardType> get discoverOrder => CardType.values;

  static CardType? tryParse(dynamic raw) {
    if (raw == null) return null;
    if (raw is CardType) return raw;
    if (raw is num) {
      return switch (raw.toInt()) {
        1 => CardType.liveWork,
        2 => CardType.service,
        3 => CardType.job,
        4 => CardType.freelancer,
        5 => CardType.business,
        6 => CardType.transport,
        _ => null,
      };
    }

    final normalized = raw
        .toString()
        .trim()
        .toLowerCase()
        .replaceAll('_', '-')
        .replaceAll(RegExp(r'\s+'), '-');
    if (normalized.isEmpty) return null;

    final intVal = int.tryParse(normalized);
    if (intVal != null) {
      return tryParse(intVal);
    }

    return switch (normalized) {
      'live-work' || 'live-works' || 'livework' || 'liveworks' => CardType.liveWork,
      'service' || 'services' => CardType.service,
      'transport' || 'transports' || 'vehicle' || 'vehicles' => CardType.transport,
      'job' || 'jobs' || 'job-offer' || 'job-opening' => CardType.job,
      'freelancer' || 'freelancers' => CardType.freelancer,
      'business' || 'businesses' || 'store' || 'shop' => CardType.business,
      _ => null,
    };
  }

  static CardType fromDynamic(
    dynamic raw, {
    CardType fallback = CardType.liveWork,
  }) {
    return tryParse(raw) ?? fallback;
  }

  /// Role permissions aligned cleanly with Laravel `User::allowedCardTypes()`.
  static List<CardType> allowedForAccountType(String? accountType) {
    final role = (accountType ?? '').trim().toLowerCase();
    if (role == 'freelancer') {
      return const [
        CardType.liveWork,
        CardType.service,
        CardType.transport,
        CardType.freelancer,
      ];
    }
    if (role == 'business') {
      return const [
        CardType.liveWork,
        CardType.job,
        CardType.business,
      ];
    }
    return const [CardType.liveWork];
  }
}
