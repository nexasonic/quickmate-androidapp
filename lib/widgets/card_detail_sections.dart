import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/app_language.dart';
import '../core/app_theme.dart';
import '../models/card_type.dart';
import '../models/live_work_card_model.dart';
import '../models/user_model.dart';

String? _nonEmpty(String? value) {
  if (value == null) return null;
  final trimmed = value.trim();
  return trimmed.isEmpty ? null : trimmed;
}

/// 3-stat quick overview row modeled after `live-work-modal.blade.php`.
class CardQuickStatRow extends StatelessWidget {
  final LiveWorkCardModel card;
  final CardType cardType;

  const CardQuickStatRow({
    super.key,
    required this.card,
    required this.cardType,
  });

  @override
  Widget build(BuildContext context) {
    final accent = cardType.accentColor;
    final bg = AppTheme.isDark(context)
        ? accent.withValues(alpha: 0.18)
        : cardType.lightBgColor;

    final (String label1, String val1, IconData icon1) = switch (cardType) {
      CardType.liveWork => (
          context.tr('work_type_upper'),
          _nonEmpty(card.workType) ?? card.category?.trName(context) ?? cardType.trLabel(context),
          Icons.work_outline_rounded,
        ),
      CardType.service => (
          context.tr('service_type_upper'),
          card.category?.trName(context) ?? cardType.trLabel(context),
          Icons.build_outlined,
        ),
      CardType.transport => (
          context.tr('usage_type_upper'),
          (_nonEmpty(card.transportTypeLabel) != null && AppLanguage.currentCode == 'en')
              ? card.transportTypeLabel!.trim()
              : (card.isTransportCargo ? context.tr('cargo') : context.tr('passenger')),
          card.isTransportCargo ? Icons.local_shipping_outlined : Icons.directions_car_outlined,
        ),
      CardType.job => (
          context.tr('job_type_upper'),
          card.getTrJobTypeDisplay(context),
          Icons.work_outline_rounded,
        ),
      CardType.freelancer => (
          context.tr('expertise_upper'),
          card.getTrExpertiseLevelDisplay(context),
          Icons.workspace_premium_outlined,
        ),
      CardType.business => (
          context.tr('store_type_upper'),
          _nonEmpty(card.businessType) ?? card.category?.trName(context) ?? context.tr('retail_store'),
          Icons.storefront_outlined,
        ),
    };

    final (String label2, String val2, IconData icon2) = switch (cardType) {
      CardType.liveWork => (
          context.tr('service_area_upper'),
          _nonEmpty(card.serviceArea) ?? _nonEmpty(card.location) ?? context.tr('nearby'),
          Icons.location_on_outlined,
        ),
      CardType.service => (
          context.tr('service_area_upper'),
          _nonEmpty(card.serviceArea) ?? _nonEmpty(card.location) ?? context.tr('local_area'),
          Icons.location_on_outlined,
        ),
      CardType.transport => (
          context.tr('vehicle_upper'),
          card.displayVehicleLabel.isNotEmpty ? card.displayVehicleLabel : context.tr('vehicle_label'),
          Icons.directions_bus_outlined,
        ),
      CardType.job => (
          context.tr('workplace_upper'),
          card.isRemote ? context.tr('remote') : (_nonEmpty(card.location) ?? context.tr('on_site')),
          card.isRemote ? Icons.public_rounded : Icons.location_on_outlined,
        ),
      CardType.freelancer => (
          context.tr('availability_upper'),
          _nonEmpty(card.availability) != null
              ? AppLanguage.translateAvailabilityText(card.availability)
              : context.tr('flexible'),
          Icons.schedule_rounded,
        ),
      CardType.business => (
          context.tr('industry_upper'),
          _nonEmpty(card.industry) ?? card.category?.trName(context) ?? context.tr('local'),
          Icons.category_outlined,
        ),
    };

    final rawRate = _nonEmpty(card.rateType);
    final rateKey = (rawRate ?? 'hourly').toLowerCase();
    final rateLabel = switch (rateKey) {
      'hourly' => context.tr('hourly').toUpperCase(),
      'fixed' => context.tr('fixed_project').toUpperCase(),
      'negotiable' => context.tr('negotiable').toUpperCase(),
      _ => rawRate!.toUpperCase(),
    };

    final (String label3, String val3, IconData icon3) = switch (cardType) {
      CardType.liveWork => (
          context.tr('validity_upper'),
          card.expiryHours != null
              ? context.trParams('hours_live', {'hours': '${card.expiryHours}'})
              : card.getTrFormattedExpiresIn(context, shortOnly: true),
          Icons.timer_outlined,
        ),
      CardType.service => (
          context.tr('available_days_upper'),
          _nonEmpty(card.availableDays) ??
              (_nonEmpty(card.availability) != null
                  ? AppLanguage.translateAvailabilityText(card.availability)
                  : context.tr('available')),
          Icons.calendar_today_outlined,
        ),
      CardType.transport => (
          card.isTransportCargo ? context.tr('load_size_upper') : context.tr('seating_upper'),
          card.getTrDisplayCapacity(context),
          card.isTransportCargo ? Icons.inventory_2_outlined : Icons.airline_seat_recline_normal_rounded,
        ),
      CardType.job => (
          context.tr('experience_upper'),
          _nonEmpty(card.experienceRequired) ?? context.tr('any_exp'),
          Icons.trending_up_rounded,
        ),
      CardType.freelancer => (
          context.tr('rate_type_upper'),
          rateLabel,
          Icons.payments_outlined,
        ),
      CardType.business => (
          context.tr('operating_upper'),
          _nonEmpty(card.workingHoursDisplay) ?? context.tr('mon_sat_hours_default'),
          Icons.schedule_rounded,
        ),
    };

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 540) {
          return IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: _StatTile(label: label1, value: val1, icon: icon1, accent: accent, bg: bg)),
                const SizedBox(width: 10),
                Expanded(child: _StatTile(label: label2, value: val2, icon: icon2, accent: accent, bg: bg)),
                const SizedBox(width: 10),
                Expanded(child: _StatTile(label: label3, value: val3, icon: icon3, accent: accent, bg: bg)),
              ],
            ),
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: _StatTile(label: label1, value: val1, icon: icon1, accent: accent, bg: bg)),
                  const SizedBox(width: 10),
                  Expanded(child: _StatTile(label: label2, value: val2, icon: icon2, accent: accent, bg: bg)),
                ],
              ),
            ),
            const SizedBox(height: 10),
            _StatTile(
              label: label3,
              value: val3,
              icon: icon3,
              accent: accent,
              bg: bg,
              isFullWidth: true,
            ),
          ],
        );
      },
    );
  }
}

class _StatTile extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color accent;
  final Color bg;
  final bool isFullWidth;

  const _StatTile({
    required this.label,
    required this.value,
    required this.icon,
    required this.accent,
    required this.bg,
    this.isFullWidth = false,
  });

  @override
  Widget build(BuildContext context) {
    final labelStyle = TextStyle(
      fontSize: 10,
      fontWeight: FontWeight.w700,
      color: AppTheme.textSecondary(context),
      letterSpacing: 0.4,
    );

    if (isFullWidth) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: AppTheme.surface(context),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppTheme.border(context)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
              child: Icon(icon, size: 17, color: accent),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: labelStyle),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.textPrimary(context),
                      height: 1.25,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.surface(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.border(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(8)),
                child: Icon(icon, size: 15, color: accent),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(label, style: labelStyle),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: AppTheme.textPrimary(context),
              height: 1.25,
            ),
          ),
        ],
      ),
    );
  }
}

/// Type-specific structured detail rows, tags, portfolio/social/direct contacts.
class CardTypeSpecificationsSection extends StatelessWidget {
  final LiveWorkCardModel card;
  final CardType cardType;
  final VoidCallback? onOpenOffersTab;

  const CardTypeSpecificationsSection({
    super.key,
    required this.card,
    required this.cardType,
    this.onOpenOffersTab,
  });

  Future<void> _launchExternal(String rawUrl) async {
    var trimmed = rawUrl.trim();
    if (trimmed.isEmpty) return;
    if (!trimmed.startsWith('http://') &&
        !trimmed.startsWith('https://') &&
        !trimmed.startsWith('tel:') &&
        !trimmed.startsWith('mailto:')) {
      trimmed = 'https://$trimmed';
    }
    final uri = Uri.tryParse(trimmed);
    if (uri != null) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = cardType.accentColor;
    final rows = <_DetailSpecRowData>[];

    if (cardType == CardType.liveWork) {
      if (card.workType != null && card.workType!.isNotEmpty) {
        rows.add(_DetailSpecRowData(Icons.work_outline_rounded, context.tr('work_type_label'), card.workType!));
      }
      if (card.experienceYears != null && card.experienceYears! > 0) {
        rows.add(_DetailSpecRowData(
          Icons.workspace_premium_outlined,
          context.tr('experience'),
          context.trParams('years_value', {'count': '${card.experienceYears}'}),
        ));
      }
      rows.add(_DetailSpecRowData(
        Icons.timer_outlined,
        context.tr('live_duration'),
        card.availability != null
            ? AppLanguage.translateAvailabilityText(card.availability)
            : context.trParams('hours_value', {'count': '${card.expiryHours ?? 24}'}),
      ));
    } else if (cardType == CardType.service) {
      if (card.category != null) {
        rows.add(_DetailSpecRowData(Icons.category_outlined, context.tr('category'), card.category!.trName(context)));
      }
      if (card.availableDays != null && card.availableDays!.isNotEmpty) {
        rows.add(_DetailSpecRowData(Icons.calendar_today_outlined, context.tr('available_days_label'), card.availableDays!));
      }
      if (card.availableTiming != null && card.availableTiming!.isNotEmpty) {
        rows.add(_DetailSpecRowData(Icons.schedule_outlined, context.tr('available_timing_label'), card.availableTiming!));
      }
      if (card.serviceArea != null && card.serviceArea!.isNotEmpty) {
        rows.add(_DetailSpecRowData(Icons.map_outlined, context.tr('service_area_label'), card.serviceArea!));
      }
    } else if (cardType == CardType.transport) {
      rows.add(_DetailSpecRowData(
        Icons.commute_outlined,
        context.tr('usage_type_label'),
        (card.transportTypeLabel != null && AppLanguage.currentCode == 'en')
            ? card.transportTypeLabel!
            : (card.isTransportCargo ? context.tr('cargo_goods') : context.tr('passenger')),
      ));
      if (card.displayVehicleLabel.isNotEmpty) {
        rows.add(_DetailSpecRowData(Icons.directions_bus_outlined, context.tr('vehicle_label'), card.displayVehicleLabel));
      }
      rows.add(_DetailSpecRowData(
        card.isTransportCargo ? Icons.inventory_2_outlined : Icons.airline_seat_recline_normal_rounded,
        card.isTransportCargo ? context.tr('goods_load_size') : context.tr('passengers_label'),
        card.getTrDisplayCapacity(context),
      ));
      rows.add(_DetailSpecRowData(
        card.useLiveLocation ? Icons.my_location_rounded : Icons.location_on_outlined,
        context.tr('location_mode'),
        card.useLiveLocation ? context.tr('live_gps_location') : (card.location ?? context.tr('fixed_location')),
      ));
    } else if (cardType == CardType.job) {
      rows.add(_DetailSpecRowData(Icons.badge_outlined, context.tr('job_type_label'), card.getTrJobTypeDisplay(context)));
      rows.add(_DetailSpecRowData(Icons.payments_outlined, context.tr('offered_salary_label'), card.getTrFormattedPrice(context)));
      final vacCount = card.vacancies ?? 1;
      rows.add(_DetailSpecRowData(
        Icons.people_outline_rounded,
        context.tr('vacancies_label'),
        '$vacCount ${vacCount > 1 ? context.tr('openings_plural') : context.tr('opening_singular')}',
      ));
      rows.add(_DetailSpecRowData(
        card.isRemote ? Icons.public_rounded : Icons.business_outlined,
        context.tr('workplace_label'),
        card.isRemote ? context.tr('remote_friendly') : (card.location ?? context.tr('on_site')),
      ));
      if (card.experienceRequired != null && card.experienceRequired!.isNotEmpty) {
        rows.add(_DetailSpecRowData(Icons.trending_up_rounded, context.tr('experience'), card.experienceRequired!));
      }
      if (card.educationRequired != null && card.educationRequired!.isNotEmpty) {
        rows.add(_DetailSpecRowData(Icons.school_outlined, context.tr('education_label'), card.educationRequired!));
      }
    } else if (cardType == CardType.freelancer) {
      rows.add(_DetailSpecRowData(Icons.workspace_premium_outlined, context.tr('expertise_level_label'), card.getTrExpertiseLevelDisplay(context)));
      rows.add(_DetailSpecRowData(Icons.payments_outlined, context.tr('rate_pricing_label'), card.getTrFormattedPrice(context)));
      if (card.availability != null && card.availability!.isNotEmpty) {
        rows.add(_DetailSpecRowData(
          Icons.schedule_outlined,
          context.tr('availability'),
          AppLanguage.translateAvailabilityText(card.availability),
        ));
      }
      rows.add(_DetailSpecRowData(
        card.isRemote ? Icons.public_rounded : Icons.location_on_outlined,
        context.tr('work_mode_label'),
        card.isRemote ? context.tr('remote_and_onsite') : (card.location ?? context.tr('local_area')),
      ));
    } else if (cardType == CardType.business) {
      if (card.businessType != null && card.businessType!.isNotEmpty) {
        rows.add(_DetailSpecRowData(Icons.storefront_outlined, context.tr('store_type_label'), card.businessType!));
      }
      if (card.industry != null && card.industry!.isNotEmpty) {
        rows.add(_DetailSpecRowData(Icons.domain_outlined, context.tr('industry_label'), card.industry!));
      }
      if (card.workingHoursDisplay != null && card.workingHoursDisplay!.isNotEmpty) {
        rows.add(_DetailSpecRowData(Icons.schedule_outlined, context.tr('operating_hours_label'), card.workingHoursDisplay!));
      }
      if (card.email != null && card.email!.isNotEmpty) {
        rows.add(_DetailSpecRowData(
          Icons.email_outlined,
          context.tr('business_email_label'),
          card.email!,
          onTap: () => _launchExternal('mailto:${card.email!}'),
        ));
      }
    }

    final tags = card.displayTags;
    final tagsTitle = switch (cardType) {
      CardType.service => context.tr('tools_used'),
      CardType.transport => context.tr('vehicle_features'),
      CardType.job => context.tr('required_skills'),
      CardType.freelancer => context.tr('skills_expertise'),
      CardType.business => context.tr('business_highlights'),
      CardType.liveWork => context.tr('skills_and_services'),
    };

    final UserModel? owner = card.user;
    final hasDirectContacts = owner != null &&
        ((owner.showPhone && (owner.phone?.isNotEmpty ?? false)) ||
            (owner.showWhatsapp && (owner.whatsapp?.isNotEmpty ?? false)) ||
            (owner.showSocialLinks &&
                ((owner.linkedin?.isNotEmpty ?? false) ||
                    (owner.instagram?.isNotEmpty ?? false) ||
                    (owner.website?.isNotEmpty ?? false))) ||
            card.socialLinks.isNotEmpty);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Business Active Offer Highlight
        if (cardType == CardType.business && card.latestPost != null) ...[
          GestureDetector(
            onTap: onOpenOffersTab,
            child: Container(
              margin: const EdgeInsets.only(bottom: 14),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [Color(0xFFFFF7ED), Color(0xFFFFFBEB)]),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFFED7AA)),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF97316),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      card.latestPost!.badgeText?.isNotEmpty == true
                          ? AppLanguage.translateBadgeText(card.latestPost!.badgeText)
                          : AppLanguage.translateBadgeText(card.latestPost!.postType),
                      style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w900),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          card.latestPost!.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
                        ),
                        if (card.latestPost!.description != null)
                          Text(
                            card.latestPost!.description!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                          ),
                      ],
                    ),
                  ),
                  Text(
                    context.tr('offers_arrow'),
                    style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: accent),
                  ),
                ],
              ),
            ),
          ),
        ],

        if (rows.isNotEmpty) ...[
          Container(
            decoration: BoxDecoration(
              color: AppTheme.surface(context),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppTheme.border(context)),
            ),
            child: Column(
              children: List.generate(rows.length, (i) {
                final r = rows[i];
                return Column(
                  children: [
                    if (i > 0) Divider(height: 1, color: AppTheme.divider(context)),
                    InkWell(
                      onTap: r.onTap,
                      borderRadius: BorderRadius.circular(18),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(top: 1),
                              child: Icon(r.icon, size: 17, color: accent),
                            ),
                            const SizedBox(width: 10),
                            SizedBox(
                              width: 115,
                              child: Text(
                                r.label,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.textSecondary(context),
                                ),
                              ),
                            ),
                            Expanded(
                              child: Text(
                                r.value,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.bold,
                                  color: r.onTap != null ? accent : AppTheme.textPrimary(context),
                                  decoration: r.onTap != null ? TextDecoration.underline : null,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                );
              }),
            ),
          ),
          const SizedBox(height: 14),
        ],

        // Freelancer Portfolio Action
        if (cardType == CardType.freelancer &&
            card.portfolioUrl != null &&
            card.portfolioUrl!.trim().isNotEmpty) ...[
          InkWell(
            onTap: () => _launchExternal(card.portfolioUrl!),
            borderRadius: BorderRadius.circular(14),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: cardType.lightBgColor,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: accent.withValues(alpha: 0.35)),
              ),
              child: Row(
                children: [
                  Icon(Icons.open_in_new_rounded, size: 18, color: accent),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.tr('portfolio_upper'),
                          style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w900, color: accent),
                        ),
                        Text(
                          card.portfolioUrl!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.textPrimary(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
        ],

        // Skills / Tools / Features Chips
        if (tags.isNotEmpty) ...[
          Text(
            tagsTitle,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: AppTheme.textPrimary(context),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: tags
                .map(
                  (t) => Container(
                    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppTheme.isDark(context)
                          ? accent.withValues(alpha: 0.16)
                          : cardType.lightBgColor,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: accent.withValues(alpha: 0.3)),
                    ),
                    child: Text(
                      t,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.isDark(context) ? Colors.white : accent,
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 14),
        ],

        // Direct Contact & Business Social Links
        if (hasDirectContacts) ...[
          Text(
            context.tr('direct_contact_links'),
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.bold,
              color: AppTheme.textPrimary(context),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (owner.showPhone && (owner.phone?.isNotEmpty ?? false))
                _ContactActionChip(
                  icon: Icons.call_rounded,
                  label: context.trParams('call_phone', {'phone': owner.phone!}),
                  color: const Color(0xFF2563EB),
                  onTap: () => _launchExternal('tel:${owner.phone}'),
                ),
              if (owner.showWhatsapp && (owner.whatsapp?.isNotEmpty ?? false))
                _ContactActionChip(
                  icon: Icons.chat_rounded,
                  label: context.tr('whatsapp'),
                  color: const Color(0xFF059669),
                  onTap: () {
                    final digits = owner.whatsapp!.replaceAll(RegExp(r'[^0-9]'), '');
                    _launchExternal('https://wa.me/$digits');
                  },
                ),
              if (owner.showSocialLinks && (owner.website?.isNotEmpty ?? false))
                _ContactActionChip(
                  icon: Icons.language_rounded,
                  label: context.tr('website'),
                  color: const Color(0xFF475569),
                  onTap: () => _launchExternal(owner.website!),
                ),
              for (final entry in card.socialLinks.entries)
                _ContactActionChip(
                  icon: Icons.public_rounded,
                  label: '${entry.key[0].toUpperCase()}${entry.key.substring(1)}',
                  color: accent,
                  onTap: () => _launchExternal(entry.value),
                ),
            ],
          ),
          const SizedBox(height: 14),
        ],
      ],
    );
  }
}

class _DetailSpecRowData {
  final IconData icon;
  final String label;
  final String value;
  final VoidCallback? onTap;

  _DetailSpecRowData(this.icon, this.label, this.value, {this.onTap});
}

class _ContactActionChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _ContactActionChip({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.3)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: color),
            ),
          ],
        ),
      ),
    );
  }
}

/// Business Storefront Products & Menu Tab Content
class BusinessItemsTabView extends StatefulWidget {
  final List<BusinessItemModel> items;
  final void Function(String imageUrl) onImageTap;

  const BusinessItemsTabView({
    super.key,
    required this.items,
    required this.onImageTap,
  });

  @override
  State<BusinessItemsTabView> createState() => _BusinessItemsTabViewState();
}

class _BusinessItemsTabViewState extends State<BusinessItemsTabView> {
  String _search = '';
  String _selectedCat = 'All';

  @override
  Widget build(BuildContext context) {
    const accent = Color(0xFFD97706);
    final categories = <String>{
      'All',
      ...widget.items
          .map((i) => i.category?.trim() ?? '')
          .where((c) => c.isNotEmpty),
    }.toList();

    final filtered = widget.items.where((item) {
      final matchesSearch = _search.isEmpty ||
          item.name.toLowerCase().contains(_search.toLowerCase()) ||
          (item.description?.toLowerCase().contains(_search.toLowerCase()) ?? false);
      final matchesCat = _selectedCat == 'All' || (item.category ?? '') == _selectedCat;
      return matchesSearch && matchesCat;
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          onChanged: (v) => setState(() => _search = v.trim()),
          decoration: InputDecoration(
            hintText: context.tr('search_menu_items_hint'),
            prefixIcon: const Icon(Icons.search_rounded, size: 19, color: accent),
            filled: true,
            fillColor: AppTheme.surface(context),
            isDense: true,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: AppTheme.border(context)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: AppTheme.border(context)),
            ),
          ),
        ),
        if (categories.length > 1) ...[
          const SizedBox(height: 10),
          SizedBox(
            height: 32,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: categories.length,
              separatorBuilder: (_, _) => const SizedBox(width: 6),
              itemBuilder: (context, idx) {
                final cat = categories[idx];
                final active = _selectedCat == cat;
                return ChoiceChip(
                  label: Text(
                    cat == 'All' ? context.tr('all') : cat,
                    style: TextStyle(fontSize: 11, color: active ? Colors.white : AppTheme.textPrimary(context)),
                  ),
                  selected: active,
                  selectedColor: accent,
                  backgroundColor: AppTheme.surface(context),
                  onSelected: (_) => setState(() => _selectedCat = cat),
                );
              },
            ),
          ),
        ],
        const SizedBox(height: 14),
        if (filtered.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              color: AppTheme.surface(context),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppTheme.border(context)),
            ),
            child: Column(
              children: [
                const Icon(Icons.restaurant_menu_rounded, size: 40, color: accent),
                const SizedBox(height: 8),
                Text(
                  context.tr('no_items_listed_yet'),
                  style: TextStyle(fontWeight: FontWeight.bold, color: AppTheme.textPrimary(context)),
                ),
                const SizedBox(height: 4),
                Text(
                  context.tr('no_items_listed_desc'),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: AppTheme.textSecondary(context)),
                ),
              ],
            ),
          )
        else
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: filtered.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              childAspectRatio: 0.78,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
            ),
            itemBuilder: (context, index) {
              final item = filtered[index];
              return Container(
                decoration: BoxDecoration(
                  color: AppTheme.surface(context),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppTheme.border(context)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    GestureDetector(
                      onTap: item.imageUrl != null ? () => widget.onImageTap(item.imageUrl!) : null,
                      child: SizedBox(
                        height: 100,
                        width: double.infinity,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            ClipRRect(
                              borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
                              child: item.imageUrl != null
                                  ? Image.network(item.imageUrl!, fit: BoxFit.cover)
                                  : Container(
                                      color: const Color(0xFFFFFBEB),
                                      child: const Icon(Icons.inventory_2_outlined, color: accent, size: 32),
                                    ),
                            ),
                            if (item.formattedPrice != null)
                              Positioned(
                                bottom: 6,
                                right: 6,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.78),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    item.formattedPrice!,
                                    style: const TextStyle(color: Color(0xFFFCD34D), fontSize: 11, fontWeight: FontWeight.w900),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.all(10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: AppTheme.textPrimary(context)),
                                ),
                                if (item.description != null && item.description!.isNotEmpty) ...[
                                  const SizedBox(height: 3),
                                  Text(
                                    item.description!,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(fontSize: 10.5, color: AppTheme.textSecondary(context)),
                                  ),
                                ],
                              ],
                            ),
                            Row(
                              children: [
                                Container(
                                  width: 6,
                                  height: 6,
                                  decoration: BoxDecoration(
                                    color: item.isAvailable ? const Color(0xFF10B981) : Colors.grey,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  item.isAvailable ? context.tr('available') : context.tr('out_of_stock'),
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    color: item.isAvailable ? const Color(0xFF059669) : Colors.grey,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
      ],
    );
  }
}

/// Business Storefront Offers & Updates Tab Content
class BusinessPostsTabView extends StatelessWidget {
  final List<BusinessPostModel> posts;
  final void Function(String imageUrl) onImageTap;

  const BusinessPostsTabView({
    super.key,
    required this.posts,
    required this.onImageTap,
  });

  @override
  Widget build(BuildContext context) {
    const accent = Color(0xFFF97316);
    if (posts.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(28),
        decoration: BoxDecoration(
          color: AppTheme.surface(context),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppTheme.border(context)),
        ),
        child: Column(
          children: [
            const Icon(Icons.campaign_outlined, size: 42, color: accent),
            const SizedBox(height: 8),
            Text(
              context.tr('no_active_offers_now'),
              style: TextStyle(fontWeight: FontWeight.bold, color: AppTheme.textPrimary(context)),
            ),
            const SizedBox(height: 4),
            Text(
              context.tr('no_active_offers_desc'),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: AppTheme.textSecondary(context)),
            ),
          ],
        ),
      );
    }

    return Column(
      children: posts
          .map(
            (post) => Container(
              margin: const EdgeInsets.only(bottom: 14),
              decoration: BoxDecoration(
                color: AppTheme.surface(context),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppTheme.border(context)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (post.imageUrl != null)
                    GestureDetector(
                      onTap: () => onImageTap(post.imageUrl!),
                      child: ClipRRect(
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
                        child: Image.network(
                          post.imageUrl!,
                          height: 165,
                          width: double.infinity,
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: accent,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                post.badgeText?.isNotEmpty == true
                                    ? AppLanguage.translateBadgeText(post.badgeText)
                                    : AppLanguage.translateBadgeText(post.postType),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                            if (post.postedAtHuman != null && post.postedAtHuman!.isNotEmpty)
                              Text(
                                AppLanguage.translateHumanTime(post.postedAtHuman!),
                                style: TextStyle(fontSize: 11, color: AppTheme.textSecondary(context)),
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          post.title,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.textPrimary(context),
                          ),
                        ),
                        if (post.description != null && post.description!.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(
                            post.description!,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: AppTheme.textSecondary(context),
                              height: 1.4,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          )
          .toList(),
    );
  }
}
