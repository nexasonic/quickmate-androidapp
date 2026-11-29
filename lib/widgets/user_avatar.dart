import 'package:flutter/material.dart';
import '../core/api_config.dart';

/// Circular user avatar that safely renders a network image with an automatic
/// fallback widget (e.g., initials or icon) if empty or if image loading fails.
class UserAvatar extends StatelessWidget {
  final String? imageUrl;
  final double radius;
  final Color? backgroundColor;
  final Widget? fallback;
  final IconData fallbackIcon;
  final double? fallbackIconSize;
  final Color fallbackIconColor;

  const UserAvatar({
    super.key,
    required this.imageUrl,
    this.radius = 20,
    this.backgroundColor,
    this.fallback,
    this.fallbackIcon = Icons.person,
    this.fallbackIconSize,
    this.fallbackIconColor = Colors.white,
  });

  @override
  Widget build(BuildContext context) {
    final size = radius * 2;
    final resolvedUrl = (imageUrl != null && imageUrl!.trim().isNotEmpty)
        ? ApiConfig.fixImageUrl(imageUrl)
        : '';

    final Widget fallbackContent = Center(
      child: fallback ??
          Icon(
            fallbackIcon,
            color: fallbackIconColor,
            size: fallbackIconSize ?? radius,
          ),
    );

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: backgroundColor ?? Theme.of(context).colorScheme.primary,
      ),
      child: ClipOval(
        child: resolvedUrl.isNotEmpty
            ? Image.network(
                resolvedUrl,
                width: size,
                height: size,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => fallbackContent,
              )
            : fallbackContent,
      ),
    );
  }
}
