import 'package:flutter/material.dart';
import '../core/app_language.dart';
import '../core/app_theme.dart';
import '../models/card_type.dart';
import '../models/live_work_card_model.dart';
import '../services/presence_service.dart';
import 'user_avatar.dart';

/// Shared helper widgets & 6 web-matched card layouts for Discover / Home.

class DiscoverCardDispatcher extends StatelessWidget {
  final LiveWorkCardModel card;
  final VoidCallback onTap;
  final VoidCallback onBookmarkTap;
  final VoidCallback? onChatTap;

  const DiscoverCardDispatcher({
    super.key,
    required this.card,
    required this.onTap,
    required this.onBookmarkTap,
    this.onChatTap,
  });

  @override
  Widget build(BuildContext context) {
    final type = card.resolvedCardType;
    return GestureDetector(
      onTap: onTap,
      child: switch (type) {
        CardType.liveWork => DiscoverLiveWorkCard(
            item: card,
            onBookmarkTap: onBookmarkTap,
          ),
        CardType.service => DiscoverServiceCard(
            item: card,
            onBookmarkTap: onBookmarkTap,
            onChatTap: onChatTap,
          ),
        CardType.transport => DiscoverTransportCard(
            item: card,
            onBookmarkTap: onBookmarkTap,
            onChatTap: onChatTap,
          ),
        CardType.job => DiscoverJobCard(
            item: card,
            onBookmarkTap: onBookmarkTap,
            onChatTap: onChatTap,
          ),
        CardType.freelancer => DiscoverFreelancerCard(
            item: card,
            onBookmarkTap: onBookmarkTap,
            onChatTap: onChatTap,
          ),
        CardType.business => DiscoverBusinessCard(
            item: card,
            onBookmarkTap: onBookmarkTap,
            onChatTap: onChatTap,
          ),
      },
    );
  }
}

/// 1. Live Work Card (2-column grid tile, Teal #2d7a6f — Priority #1)
class DiscoverLiveWorkCard extends StatelessWidget {
  final LiveWorkCardModel item;
  final VoidCallback onBookmarkTap;

  const DiscoverLiveWorkCard({
    super.key,
    required this.item,
    required this.onBookmarkTap,
  });

  @override
  Widget build(BuildContext context) {
    final primaryDark = AppTheme.primary(context);
    final image = item.thumbnailUrl ?? (item.images.isNotEmpty ? item.images.first : null);
    final isOnline = item.user?.isOnline ?? item.isActive;
    final userName = item.user?.name ?? item.title;

    return Container(
      decoration: _cardBoxDecoration(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            children: [
              _CardNetworkBanner(
                imageUrl: image,
                height: 90,
                fallbackIcon: Icons.work_outline,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
              ),
              Positioned(
                top: 8,
                left: 8,
                right: 8,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: isOnline
                              ? const Color(0xFF10B981)
                              : const Color(0xFF334155).withValues(alpha: 0.9),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 6,
                              height: 6,
                              decoration: const BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                isOnline ? context.tr('online') : item.getTrFormattedLastSeen(context),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 9,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    _BookmarkHeartButton(
                      isFavorite: item.isFavorite,
                      onTap: onBookmarkTap,
                    ),
                  ],
                ),
              ),
            ],
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: SingleChildScrollView(
                      physics: const NeverScrollableScrollPhysics(),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  userName.toUpperCase(),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w900,
                                    fontSize: 11.5,
                                    color: AppTheme.textPrimary(context),
                                    letterSpacing: 0.3,
                                  ),
                                ),
                              ),
                              if (item.user?.isVerified == true) ...[
                                const SizedBox(width: 4),
                                const Icon(Icons.check_circle_rounded, color: Color(0xFF10B981), size: 13),
                              ],
                            ],
                          ),
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              const Icon(Icons.star_rounded, size: 12, color: Color(0xFFFFB800)),
                              const SizedBox(width: 2),
                              Text(
                                item.rating.toStringAsFixed(1),
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 10,
                                  color: AppTheme.textPrimary(context),
                                ),
                              ),
                              Text(
                                ' (${item.reviewsCount})',
                                style: TextStyle(
                                  fontSize: 9,
                                  color: AppTheme.textSecondary(context),
                                ),
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  '• ${item.workType ?? item.category?.trName(context) ?? context.tr('driving')}',
                                  style: TextStyle(
                                    fontSize: 9.5,
                                    color: AppTheme.textSecondary(context),
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 5),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                            decoration: BoxDecoration(
                              color: AppTheme.isDark(context)
                                  ? const Color(0xFF134E4A)
                                  : const Color(0xFFE6F4F1),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: AppTheme.isDark(context)
                                    ? const Color(0xFF115E59)
                                    : const Color(0xFFC7F3E2),
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.bolt_rounded,
                                  size: 11,
                                  color: AppTheme.isDark(context)
                                      ? const Color(0xFF2DD4BF)
                                      : primaryDark,
                                ),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    item.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.bold,
                                      color: AppTheme.isDark(context)
                                          ? const Color(0xFF2DD4BF)
                                          : primaryDark,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Icon(Icons.access_time_rounded, size: 10, color: AppTheme.textSecondary(context)),
                              const SizedBox(width: 3),
                              Text(
                                item.getTrFormattedTimeAgo(context),
                                style: TextStyle(
                                  fontSize: 9,
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.textSecondary(context),
                                ),
                              ),
                              if (item.experienceYears != null && item.experienceYears! > 0) ...[
                                Text(
                                  ' • ${item.experienceYears} ${context.tr('yr_exp')}',
                                  style: TextStyle(
                                    fontSize: 9,
                                    fontWeight: FontWeight.w600,
                                    color: AppTheme.textSecondary(context),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 3),
                          Row(
                            children: [
                              Icon(
                                Icons.location_on_outlined,
                                size: 11,
                                color: AppTheme.isDark(context)
                                    ? const Color(0xFF2DD4BF)
                                    : const Color(0xFF094943),
                              ),
                              const SizedBox(width: 3),
                              Expanded(
                                child: Text(
                                  item.getTrLocationSummary(
                                    context,
                                    PresenceService.currentLatitude,
                                    PresenceService.currentLongitude,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 9,
                                    color: AppTheme.isDark(context)
                                        ? const Color(0xFF2DD4BF)
                                        : const Color(0xFF094943),
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  _PricePillBadge(
                    label: item.getTrFormattedPrice(context),
                    isNegotiable: item.price == null || item.price == 0,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 2. Service Card (Full-width top-banner card, Orange #e8441a)
class DiscoverServiceCard extends StatelessWidget {
  final LiveWorkCardModel item;
  final VoidCallback onBookmarkTap;
  final VoidCallback? onChatTap;

  const DiscoverServiceCard({
    super.key,
    required this.item,
    required this.onBookmarkTap,
    this.onChatTap,
  });

  @override
  Widget build(BuildContext context) {
    const accent = Color(0xFFE8441A);
    final isDark = AppTheme.isDark(context);
    final image = item.thumbnailUrl ?? (item.images.isNotEmpty ? item.images.first : null);
    final providerName = item.user?.name ?? context.tr('service_provider');
    final displayRating = item.reviewsCount > 0 ? item.rating : 0.0;

    return _UniformHeightCardShell(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            children: [
              _CardNetworkBanner(
                imageUrl: image,
                height: 110,
                fallbackIcon: Icons.handyman_rounded,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                showBottomScrim: true,
                fallbackIconColor: isDark ? const Color(0xFFFB923C) : accent,
                fallbackGradientColors: isDark
                    ? const [Color(0xFF431407), Color(0xFF7C2D12)]
                    : const [Color(0xFFFFF7ED), Color(0xFFFED7AA)],
              ),
              Positioned(
                top: 9,
                left: 9,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFF10B981),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        context.tr('active'),
                        style: const TextStyle(color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                top: 9,
                right: 9,
                child: _BookmarkHeartButton(
                  isFavorite: item.isFavorite,
                  onTap: onBookmarkTap,
                ),
              ),
              Positioned(
                bottom: 9,
                left: 9,
                right: 9,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    if (item.category != null)
                      Flexible(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEF0EC).withValues(alpha: 0.95),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            item.category!.trName(context),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: accent,
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      )
                    else
                      const SizedBox.shrink(),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF0F172A).withValues(alpha: 0.92)
                            : Colors.white.withValues(alpha: 0.96),
                        borderRadius: BorderRadius.circular(9),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.14),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Text(
                        item.getTrFormattedPrice(context),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: isDark ? const Color(0xFFFB923C) : accent,
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 11, 14, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.textPrimary(context),
                  ),
                ),
                const SizedBox(height: 5),
                Row(
                  children: [
                    UserAvatar(imageUrl: item.user?.avatarUrl, radius: 10, fallbackIconSize: 11),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        providerName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textSecondary(context),
                        ),
                      ),
                    ),
                    if (item.user?.isVerified == true) ...[
                      const SizedBox(width: 3),
                      const Icon(Icons.verified_rounded, size: 13, color: Color(0xFF2563EB)),
                    ],
                    const SizedBox(width: 6),
                    const Icon(Icons.star_rounded, size: 13, color: Color(0xFFF59E0B)),
                    Text(
                      ' ${displayRating.toStringAsFixed(1)} (${item.reviewsCount})',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textPrimary(context),
                      ),
                    ),
                  ],
                ),
                if ((item.availableDays != null && item.availableDays!.isNotEmpty) ||
                    (item.availableTiming != null && item.availableTiming!.isNotEmpty)) ...[
                  const SizedBox(height: 7),
                  Wrap(
                    spacing: 6,
                    runSpacing: 5,
                    children: [
                      if (item.availableDays != null && item.availableDays!.isNotEmpty)
                        _MetaTagPill(
                          icon: Icons.calendar_today_rounded,
                          label: item.availableDays!,
                          bgColor: const Color(0xFFFFF7ED),
                          textColor: const Color(0xFFC2410C),
                        ),
                      if (item.availableTiming != null && item.availableTiming!.isNotEmpty)
                        _MetaTagPill(
                          icon: Icons.schedule_rounded,
                          label: item.availableTiming!,
                          bgColor: AppTheme.subtleBackground(context),
                          textColor: AppTheme.textSecondary(context),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(Icons.location_on_outlined, size: 12, color: accent),
                    const SizedBox(width: 3),
                    Expanded(
                      child: Text(
                        item.getTrLocationSummary(
                          context,
                          PresenceService.currentLatitude,
                          PresenceService.currentLongitude,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.textSecondary(context),
                        ),
                      ),
                    ),
                  ],
                ),
                if (item.description != null && item.description!.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    item.description!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11, color: AppTheme.textSecondary(context)),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
      footer: _CardActionFooter(
        updatedText: item.getTrFormattedTimeAgo(context),
        viewsCount: item.viewsCount,
        accent: accent,
        allowMessages: item.user?.allowMessages ?? true,
        onChatTap: onChatTap,
      ),
    );
  }
}

/// 3. Transport Card (Full-width top-banner mobility card, Cyan #0891b2)
class DiscoverTransportCard extends StatelessWidget {
  final LiveWorkCardModel item;
  final VoidCallback onBookmarkTap;
  final VoidCallback? onChatTap;

  const DiscoverTransportCard({
    super.key,
    required this.item,
    required this.onBookmarkTap,
    this.onChatTap,
  });

  @override
  Widget build(BuildContext context) {
    const accent = Color(0xFF0891B2);
    final isDark = AppTheme.isDark(context);
    final isCargo = item.isTransportCargo;
    final badgeColor = isCargo ? const Color(0xFFD97706) : accent;
    final image = item.thumbnailUrl ?? (item.images.isNotEmpty ? item.images.first : null);
    final vehicle = item.displayVehicleLabel;
    final rawOwnerName = item.user?.name.trim() ?? '';
    final ownerName = rawOwnerName.isNotEmpty ? rawOwnerName : context.tr('vehicle_owner');
    final displayRating = item.reviewsCount > 0 ? item.rating : 0.0;
    final typeLabel = (item.transportTypeLabel != null && AppLanguage.currentCode == 'en')
        ? item.transportTypeLabel!
        : (isCargo ? context.tr('cargo') : context.tr('passenger'));

    return _UniformHeightCardShell(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            children: [
              _CardNetworkBanner(
                imageUrl: image,
                height: 114,
                fallbackIcon: isCargo ? Icons.local_shipping_rounded : Icons.directions_car_rounded,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                showBottomScrim: true,
                fallbackIconColor: isDark && !isCargo ? const Color(0xFF22D3EE) : badgeColor,
                fallbackGradientColors: isDark
                    ? (isCargo
                        ? const [Color(0xFF451A03), Color(0xFF78350F)]
                        : const [Color(0xFF083344), Color(0xFF164E63)])
                    : (isCargo
                        ? const [Color(0xFFFFFBEB), Color(0xFFFEF3C7)]
                        : const [Color(0xFFECFEFF), Color(0xFFCFFAFE)]),
              ),
              Positioned(
                top: 9,
                left: 9,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: badgeColor,
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.16),
                        blurRadius: 4,
                        offset: const Offset(0, 1),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isCargo ? Icons.local_shipping_rounded : Icons.directions_car_rounded,
                        size: 11,
                        color: Colors.white,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        typeLabel,
                        style: const TextStyle(color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                top: 9,
                right: 9,
                child: _BookmarkHeartButton(
                  isFavorite: item.isFavorite,
                  onTap: onBookmarkTap,
                ),
              ),
              Positioned(
                bottom: 9,
                left: 9,
                right: 9,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    if (item.useLiveLocation)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFF10B981).withValues(alpha: 0.94),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.my_location_rounded, size: 10, color: Colors.white),
                            const SizedBox(width: 4),
                            Text(
                              context.tr('live_gps_prefix'),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      const SizedBox.shrink(),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF0F172A).withValues(alpha: 0.92)
                            : Colors.white.withValues(alpha: 0.96),
                        borderRadius: BorderRadius.circular(9),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.14),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Text(
                        item.getTrFormattedPrice(context),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: isCargo
                              ? const Color(0xFFD97706)
                              : (isDark ? const Color(0xFF22D3EE) : accent),
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 11, 14, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.textPrimary(context),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _MetaTagPill(
                      icon: isCargo ? Icons.inventory_2_outlined : Icons.airline_seat_recline_normal_rounded,
                      label: item.getTrDisplayCapacity(context),
                      bgColor: isCargo ? const Color(0xFFFFFBEB) : const Color(0xFFE0F2FE),
                      textColor: isCargo ? const Color(0xFFB45309) : const Color(0xFF0369A1),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                Row(
                  children: [
                    UserAvatar(
                      imageUrl: item.user?.avatarUrl,
                      radius: 10,
                      fallbackIconSize: 11,
                    ),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        ownerName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textSecondary(context),
                        ),
                      ),
                    ),
                    if (item.user?.isVerified == true) ...[
                      const SizedBox(width: 3),
                      const Icon(Icons.verified_rounded, size: 13, color: Color(0xFF2563EB)),
                    ],
                    const SizedBox(width: 6),
                    const Icon(Icons.star_rounded, size: 13, color: Color(0xFFF59E0B)),
                    Text(
                      ' ${displayRating.toStringAsFixed(1)} (${item.reviewsCount})',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textPrimary(context),
                      ),
                    ),
                  ],
                ),
                if (vehicle.isNotEmpty || item.category != null || item.features.isNotEmpty) ...[
                  const SizedBox(height: 7),
                  Wrap(
                    spacing: 6,
                    runSpacing: 5,
                    children: [
                      if (vehicle.isNotEmpty)
                        _MetaTagPill(
                          icon: Icons.directions_bus_outlined,
                          label: vehicle,
                          bgColor: const Color(0xFFECFEFF),
                          textColor: const Color(0xFF0E7490),
                        ),
                      if (item.category != null)
                        _MetaTagPill(
                          label: item.category!.trName(context),
                          bgColor: AppTheme.subtleBackground(context),
                          textColor: AppTheme.textSecondary(context),
                        ),
                      ...item.features.take(3).map((f) => _SmallChipTag(label: f)),
                    ],
                  ),
                ],
                const SizedBox(height: 6),
                Row(
                  children: [
                    Icon(
                      item.useLiveLocation ? Icons.my_location_rounded : Icons.location_on_outlined,
                      size: 12,
                      color: item.useLiveLocation ? const Color(0xFF10B981) : accent,
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        item.useLiveLocation
                            ? '${context.tr('live_gps_prefix')} • ${item.getTrLocationSummary(context, PresenceService.currentLatitude, PresenceService.currentLongitude)}'
                            : item.getTrLocationSummary(context, PresenceService.currentLatitude, PresenceService.currentLongitude),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.textSecondary(context),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
      footer: _CardActionFooter(
        updatedText: item.getTrFormattedTimeAgo(context),
        viewsCount: item.viewsCount,
        accent: accent,
        allowMessages: item.user?.allowMessages ?? true,
        onChatTap: onChatTap,
      ),
    );
  }
}

/// 4. Job Card (Full-width top-banner recruitment card, Blue #2563eb)
class DiscoverJobCard extends StatelessWidget {
  final LiveWorkCardModel item;
  final VoidCallback onBookmarkTap;
  final VoidCallback? onChatTap;

  const DiscoverJobCard({
    super.key,
    required this.item,
    required this.onBookmarkTap,
    this.onChatTap,
  });

  @override
  Widget build(BuildContext context) {
    const accent = Color(0xFF2563EB);
    final isDark = AppTheme.isDark(context);
    final image = item.thumbnailUrl ?? (item.images.isNotEmpty ? item.images.first : null);
    final employerName = item.user?.name ?? context.tr('employer_label');

    return _UniformHeightCardShell(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            children: [
              _CardNetworkBanner(
                imageUrl: image,
                height: 98,
                fallbackIcon: Icons.business_center_rounded,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                showBottomScrim: true,
                fallbackIconColor: isDark ? const Color(0xFF60A5FA) : accent,
                fallbackGradientColors: isDark
                    ? const [Color(0xFF172554), Color(0xFF1E3A8A)]
                    : const [Color(0xFFEFF6FF), Color(0xFFDBEAFE)],
              ),
              Positioned(
                top: 9,
                left: 9,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: accent,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        item.getTrJobTypeDisplay(context),
                        style: const TextStyle(color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.bold),
                      ),
                    ),
                    if (item.isRemote) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFF059669),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          context.tr('remote'),
                          style: const TextStyle(color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Positioned(
                top: 9,
                right: 9,
                child: _BookmarkHeartButton(
                  isFavorite: item.isFavorite,
                  onTap: onBookmarkTap,
                ),
              ),
              Positioned(
                bottom: 9,
                left: 9,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF064E3B).withValues(alpha: 0.94)
                        : const Color(0xFFF0FDF4).withValues(alpha: 0.97),
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(color: const Color(0xFFBBF7D0)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.payments_outlined, size: 12, color: Color(0xFF059669)),
                      const SizedBox(width: 5),
                      Text(
                        item.getTrFormattedPrice(context),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                          color: isDark ? const Color(0xFF86EFAC) : const Color(0xFF047857),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 11, 14, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.textPrimary(context),
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    UserAvatar(imageUrl: item.user?.avatarUrl, radius: 11, fallbackIconSize: 12),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Row(
                        children: [
                          Flexible(
                            child: Text(
                              employerName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.textSecondary(context),
                              ),
                            ),
                          ),
                          if (item.user?.isVerified == true) ...[
                            const SizedBox(width: 4),
                            const Icon(Icons.verified_rounded, size: 13, color: accent),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    _MetaTagPill(
                      icon: Icons.people_outline_rounded,
                      label: '${item.vacancies ?? 1} ${(item.vacancies ?? 1) > 1 ? context.tr('openings_plural') : context.tr('opening_singular')}',
                      bgColor: const Color(0xFFEFF6FF),
                      textColor: accent,
                    ),
                  ],
                ),
                if ((item.experienceRequired != null && item.experienceRequired!.isNotEmpty) ||
                    (item.educationRequired != null && item.educationRequired!.isNotEmpty) ||
                    item.skillsRequired.isNotEmpty) ...[
                  const SizedBox(height: 7),
                  Wrap(
                    spacing: 5,
                    runSpacing: 5,
                    children: [
                      if (item.experienceRequired != null && item.experienceRequired!.isNotEmpty)
                        _MetaTagPill(
                          icon: Icons.work_history_outlined,
                          label: item.experienceRequired!,
                          bgColor: AppTheme.subtleBackground(context),
                          textColor: AppTheme.textSecondary(context),
                        ),
                      if (item.educationRequired != null && item.educationRequired!.isNotEmpty)
                        _MetaTagPill(
                          icon: Icons.school_outlined,
                          label: item.educationRequired!,
                          bgColor: AppTheme.subtleBackground(context),
                          textColor: AppTheme.textSecondary(context),
                        ),
                      ...item.skillsRequired.take(3).map((s) => _SmallChipTag(label: s)),
                    ],
                  ),
                ],
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(Icons.location_on_outlined, size: 12, color: accent),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        item.getTrLocationSummary(
                          context,
                          PresenceService.currentLatitude,
                          PresenceService.currentLongitude,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11, color: AppTheme.textSecondary(context)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
      footer: _CardActionFooter(
        updatedText: item.getTrFormattedTimeAgo(context),
        viewsCount: item.viewsCount,
        accent: accent,
        allowMessages: item.user?.allowMessages ?? true,
        onChatTap: onChatTap,
      ),
    );
  }
}

/// 5. Freelancer Card (Full-width informative talent card, Purple #7c3aed)
class DiscoverFreelancerCard extends StatelessWidget {
  final LiveWorkCardModel item;
  final VoidCallback onBookmarkTap;
  final VoidCallback? onChatTap;

  const DiscoverFreelancerCard({
    super.key,
    required this.item,
    required this.onBookmarkTap,
    this.onChatTap,
  });

  @override
  Widget build(BuildContext context) {
    const accent = Color(0xFF7C3AED);
    final isDark = AppTheme.isDark(context);
    final image = item.thumbnailUrl ?? (item.images.isNotEmpty ? item.images.first : null);
    final name = item.user?.name ?? context.tr('freelancer');
    final skills = item.skills.isNotEmpty ? item.skills : item.tags;
    final allowMessages = item.user?.allowMessages ?? true;
    final isOnline = item.user?.isOnline ?? item.isActive;
    final displayRating = item.reviewsCount > 0 ? item.rating : 0.0;
    final locationSummary = item.getTrLocationSummary(
      context,
      PresenceService.currentLatitude,
      PresenceService.currentLongitude,
    );

    return _UniformHeightCardShell(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            children: [
              _CardNetworkBanner(
                imageUrl: image,
                height: 114,
                fallbackIcon: Icons.workspace_premium_rounded,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                showBottomScrim: true,
                fallbackIconColor: isDark ? const Color(0xFFC084FC) : accent,
                fallbackGradientColors: isDark
                    ? const [Color(0xFF2E1065), Color(0xFF4C1D95)]
                    : const [Color(0xFFF5F3FF), Color(0xFFEDE9FE)],
              ),
              Positioned(
                top: 9,
                left: 9,
                right: 48,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: accent,
                          borderRadius: BorderRadius.circular(10),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.16),
                              blurRadius: 4,
                              offset: const Offset(0, 1),
                            ),
                          ],
                        ),
                        child: Text(
                          item.getTrExpertiseLevelDisplay(context),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: isOnline
                              ? const Color(0xFF10B981)
                              : const Color(0xFF334155).withValues(alpha: 0.9),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 6,
                              height: 6,
                              decoration: const BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                isOnline ? context.tr('online') : item.getTrFormattedLastSeen(context),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 9,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Positioned(
                top: 9,
                right: 9,
                child: _BookmarkHeartButton(
                  isFavorite: item.isFavorite,
                  onTap: onBookmarkTap,
                ),
              ),
              Positioned(
                bottom: 9,
                left: 9,
                right: 9,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    if (item.useLiveLocation)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFF10B981).withValues(alpha: 0.94),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.my_location_rounded, size: 10, color: Colors.white),
                            const SizedBox(width: 4),
                            Text(
                              context.tr('live_gps_prefix'),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      const SizedBox.shrink(),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF0F172A).withValues(alpha: 0.92)
                            : Colors.white.withValues(alpha: 0.96),
                        borderRadius: BorderRadius.circular(9),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.14),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Text(
                        item.getTrFormattedPrice(context),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: isDark ? const Color(0xFFC084FC) : accent,
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 11, 14, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.textPrimary(context),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _MetaTagPill(
                      icon: item.isRemote ? Icons.laptop_mac_rounded : Icons.location_city_rounded,
                      label: item.isRemote ? context.tr('remote') : context.tr('on_site'),
                      bgColor: item.isRemote ? const Color(0xFFEFF6FF) : const Color(0xFFF5F3FF),
                      textColor: item.isRemote ? const Color(0xFF2563EB) : accent,
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                Row(
                  children: [
                    UserAvatar(
                      imageUrl: item.user?.avatarUrl,
                      radius: 10,
                      fallbackIconSize: 11,
                    ),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textSecondary(context),
                        ),
                      ),
                    ),
                    if (item.user?.isVerified == true) ...[
                      const SizedBox(width: 3),
                      const Icon(Icons.verified_rounded, size: 13, color: accent),
                    ],
                    const SizedBox(width: 6),
                    const Icon(Icons.star_rounded, size: 13, color: Color(0xFFF59E0B)),
                    Text(
                      ' ${displayRating.toStringAsFixed(1)} (${item.reviewsCount})',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textPrimary(context),
                      ),
                    ),
                  ],
                ),
                if (item.category != null || skills.isNotEmpty) ...[
                  const SizedBox(height: 7),
                  Wrap(
                    spacing: 6,
                    runSpacing: 5,
                    children: [
                      if (item.category != null)
                        _MetaTagPill(
                          label: item.category!.trName(context),
                          bgColor: const Color(0xFFF5F3FF),
                          textColor: accent,
                        ),
                      ...skills.take(3).map((s) => _SmallChipTag(label: s)),
                      if (skills.length > 3) _SmallChipTag(label: '+${skills.length - 3}'),
                    ],
                  ),
                ],
                const SizedBox(height: 6),
                Row(
                  children: [
                    Icon(
                      item.useLiveLocation ? Icons.my_location_rounded : Icons.location_on_outlined,
                      size: 12,
                      color: item.useLiveLocation ? const Color(0xFF10B981) : accent,
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        item.useLiveLocation
                            ? '${context.tr('live_gps_prefix')} • $locationSummary'
                            : locationSummary,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.textSecondary(context),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
      footer: _CardActionFooter(
        updatedText: item.getTrFormattedTimeAgo(context),
        viewsCount: item.viewsCount,
        accent: accent,
        allowMessages: allowMessages,
        onChatTap: onChatTap,
      ),
    );
  }
}

/// 6. Business Card (Storefront Preview Card with Offer/Menu Strip, Amber #d97706)
class DiscoverBusinessCard extends StatelessWidget {
  final LiveWorkCardModel item;
  final VoidCallback onBookmarkTap;
  final VoidCallback? onChatTap;

  const DiscoverBusinessCard({
    super.key,
    required this.item,
    required this.onBookmarkTap,
    this.onChatTap,
  });

  @override
  Widget build(BuildContext context) {
    const accent = Color(0xFFD97706);
    final image = item.thumbnailUrl ?? (item.images.isNotEmpty ? item.images.first : null);
    final storeName = item.businessName ?? item.title;

    return _UniformHeightCardShell(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            children: [
              _CardNetworkBanner(
                imageUrl: image,
                height: 118,
                fallbackIcon: Icons.storefront_rounded,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                showBottomScrim: true,
                fallbackIconColor: AppTheme.isDark(context) ? const Color(0xFFFBBF24) : accent,
                fallbackGradientColors: AppTheme.isDark(context)
                    ? const [Color(0xFF451A03), Color(0xFF78350F)]
                    : const [Color(0xFFFFFBEB), Color(0xFFFDE68A)],
              ),
              if (item.businessVerified || (item.user?.isVerified ?? false))
                Positioned(
                  top: 10,
                  left: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: accent,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.verified_rounded, size: 11, color: Colors.white),
                        const SizedBox(width: 4),
                        Text(
                          context.tr('verified_store'),
                          style: const TextStyle(color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
                ),
              Positioned(
                top: 10,
                right: 10,
                child: _BookmarkHeartButton(
                  isFavorite: item.isFavorite,
                  onTap: onBookmarkTap,
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    UserAvatar(imageUrl: item.user?.avatarUrl, radius: 18, fallbackIconSize: 18),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            storeName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.textPrimary(context),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            [
                              if (item.category != null) item.category!.trName(context),
                              if (item.businessType != null && item.businessType!.isNotEmpty) item.businessType!,
                              if (item.industry != null && item.industry!.isNotEmpty) item.industry!,
                            ].join(' • '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 11, color: AppTheme.textSecondary(context)),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFFBEB),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFFDE68A)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.star_rounded, size: 13, color: Color(0xFFF59E0B)),
                          Text(
                            ' ${item.rating.toStringAsFixed(1)}',
                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF92400E)),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    if (item.workingHoursDisplay != null && item.workingHoursDisplay!.isNotEmpty)
                      _MetaTagPill(
                        icon: Icons.schedule_rounded,
                        label: item.workingHoursDisplay!,
                        bgColor: const Color(0xFFFFFBEB),
                        textColor: const Color(0xFFB45309),
                      ),
                    _MetaTagPill(
                      icon: Icons.location_on_outlined,
                      label: item.getTrLocationSummary(
                        context,
                        PresenceService.currentLatitude,
                        PresenceService.currentLongitude,
                      ),
                      bgColor: AppTheme.subtleBackground(context),
                      textColor: AppTheme.textSecondary(context),
                    ),
                  ],
                ),
                // Catalog & Offers Preview Strip
                if (item.latestPost != null) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFFFFF7ED), Color(0xFFFFFBEB)],
                      ),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFFED7AA)),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF97316),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            item.latestPost!.badgeText?.isNotEmpty == true
                                ? AppLanguage.translateBadgeText(item.latestPost!.badgeText)
                                : AppLanguage.translateBadgeText(item.latestPost!.postType),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 9,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            item.latestPost!.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF1E293B),
                            ),
                          ),
                        ),
                        Text(
                          context.tr('offers_arrow'),
                          style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: accent),
                        ),
                      ],
                    ),
                  ),
                ] else if (item.itemsCount > 0) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFFBEB),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFFDE68A)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.restaurant_menu_rounded, size: 15, color: accent),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${context.trParams('items_listed_count', {'count': '${item.itemsCount}'})}${item.featuredItem != null ? " • ${item.featuredItem!.name}" : ""}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF92400E)),
                          ),
                        ),
                        Text(
                          context.tr('menu_arrow'),
                          style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: accent),
                        ),
                      ],
                    ),
                  ),
                ],
                if (item.description != null && item.description!.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    item.description!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11.5, color: AppTheme.textSecondary(context)),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
      footer: _CardActionFooter(
        updatedText: item.getTrFormattedTimeAgo(context),
        viewsCount: item.viewsCount,
        accent: accent,
        detailsLabel: context.tr('view_store'),
        allowMessages: item.user?.allowMessages ?? true,
        onChatTap: onChatTap,
      ),
    );
  }
}

/// Wraps structured horizontal cards so they shrink-wrap when height is unbounded
/// (e.g. Discover vertical list) and stretch to identical height with a pinned
/// footer when height is bounded (e.g. Home horizontal carousels).
class _UniformHeightCardShell extends StatelessWidget {
  final Widget body;
  final Widget footer;

  const _UniformHeightCardShell({
    required this.body,
    required this.footer,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final bool fillHeight = constraints.hasBoundedHeight;
        return Container(
          height: fillHeight ? constraints.maxHeight : null,
          decoration: _cardBoxDecoration(context),
          child: Column(
            mainAxisSize: fillHeight ? MainAxisSize.max : MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (fillHeight)
                Expanded(
                  child: SingleChildScrollView(
                    physics: const NeverScrollableScrollPhysics(),
                    child: body,
                  ),
                )
              else
                body,
              footer,
            ],
          ),
        );
      },
    );
  }
}

BoxDecoration _cardBoxDecoration(BuildContext context) {
  return BoxDecoration(
    color: AppTheme.surface(context),
    borderRadius: BorderRadius.circular(20),
    boxShadow: [
      BoxShadow(
        color: Colors.black.withValues(alpha: AppTheme.isDark(context) ? 0.2 : 0.04),
        blurRadius: 14,
        offset: const Offset(0, 4),
      ),
    ],
    border: Border.all(color: AppTheme.border(context)),
  );
}

class _CardNetworkBanner extends StatelessWidget {
  final String? imageUrl;
  final double height;
  final IconData fallbackIcon;
  final BorderRadius borderRadius;
  final List<Color>? fallbackGradientColors;
  final Color? fallbackIconColor;
  final bool showBottomScrim;

  const _CardNetworkBanner({
    required this.imageUrl,
    required this.height,
    required this.fallbackIcon,
    required this.borderRadius,
    this.fallbackGradientColors,
    this.fallbackIconColor,
    this.showBottomScrim = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.isDark(context);
    final Widget fallback = fallbackGradientColors != null
        ? Container(
            height: height,
            width: double.infinity,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: fallbackGradientColors!,
              ),
            ),
            child: Center(
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.12)
                      : Colors.white.withValues(alpha: 0.85),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  fallbackIcon,
                  size: 22,
                  color: fallbackIconColor ?? AppTheme.textSecondary(context),
                ),
              ),
            ),
          )
        : Container(
            height: height,
            width: double.infinity,
            color: AppTheme.subtleBackground(context),
            child: Icon(fallbackIcon, color: fallbackIconColor ?? AppTheme.textSecondary(context)),
          );

    final hasImage = imageUrl != null && imageUrl!.isNotEmpty;

    return ClipRRect(
      borderRadius: borderRadius,
      child: hasImage
          ? SizedBox(
              height: height,
              width: double.infinity,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.network(
                    imageUrl!,
                    height: height,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    cacheWidth: 600,
                    errorBuilder: (_, _, _) => fallback,
                  ),
                  if (showBottomScrim)
                    IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            stops: const [0.0, 0.55, 1.0],
                            colors: [
                              Colors.black.withValues(alpha: 0.12),
                              Colors.transparent,
                              Colors.black.withValues(alpha: 0.28),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            )
          : fallback,
    );
  }
}

class _BookmarkHeartButton extends StatelessWidget {
  final bool isFavorite;
  final VoidCallback onTap;

  const _BookmarkHeartButton({
    required this.isFavorite,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: AppTheme.surface(context).withValues(alpha: 0.92),
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.08),
              blurRadius: 6,
            ),
          ],
        ),
        child: Icon(
          isFavorite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
          size: 16,
          color: isFavorite ? Colors.red : AppTheme.textPrimary(context),
        ),
      ),
    );
  }
}

class _PricePillBadge extends StatelessWidget {
  final String label;
  final bool isNegotiable;

  const _PricePillBadge({
    required this.label,
    required this.isNegotiable,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: isNegotiable
            ? (AppTheme.isDark(context) ? const Color(0xFF78350F) : const Color(0xFFFEF3C7))
            : (AppTheme.isDark(context) ? const Color(0xFF064E3B) : const Color(0xFFDCFCE7)),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isNegotiable
              ? (AppTheme.isDark(context) ? const Color(0xFF92400E) : const Color(0xFFFDE68A))
              : (AppTheme.isDark(context) ? const Color(0xFF047857) : const Color(0xFFBBF7D0)),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isNegotiable ? Icons.handshake_outlined : Icons.payments_outlined,
            size: 11,
            color: isNegotiable
                ? (AppTheme.isDark(context) ? const Color(0xFFFDE68A) : const Color(0xFF92400E))
                : (AppTheme.isDark(context) ? const Color(0xFF86EFAC) : const Color(0xFF166534)),
          ),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 9.5,
                color: isNegotiable
                    ? (AppTheme.isDark(context) ? const Color(0xFFFDE68A) : const Color(0xFF92400E))
                    : (AppTheme.isDark(context) ? const Color(0xFF86EFAC) : const Color(0xFF166534)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MetaTagPill extends StatelessWidget {
  final IconData? icon;
  final String label;
  final Color bgColor;
  final Color textColor;

  const _MetaTagPill({
    this.icon,
    required this.label,
    required this.bgColor,
    required this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 11, color: textColor),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: textColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SmallChipTag extends StatelessWidget {
  final String label;

  const _SmallChipTag({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: AppTheme.subtleBackground(context),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppTheme.border(context)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 9.5,
          fontWeight: FontWeight.w600,
          color: AppTheme.textSecondary(context),
        ),
      ),
    );
  }
}

class _CardActionFooter extends StatelessWidget {
  final String updatedText;
  final int viewsCount;
  final Color accent;
  final String? detailsLabel;
  final bool allowMessages;
  final VoidCallback? onChatTap;

  const _CardActionFooter({
    required this.updatedText,
    required this.viewsCount,
    required this.accent,
    this.detailsLabel,
    this.allowMessages = true,
    this.onChatTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: AppTheme.border(context))),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '$updatedText • ${context.trParams('views_count', {'count': '$viewsCount'})}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 10.5, color: AppTheme.textSecondary(context)),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: AppTheme.border(context)),
            ),
            child: Text(
              detailsLabel ?? context.tr('details'),
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: AppTheme.textPrimary(context),
              ),
            ),
          ),
          if (allowMessages) ...[
            const SizedBox(width: 8),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onChatTap,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: accent,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.chat_bubble_outline_rounded, size: 12, color: Colors.white),
                    const SizedBox(width: 4),
                    Text(
                      context.tr('chat'),
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
