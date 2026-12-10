import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../login_screen.dart';
import '../models/announcement_model.dart';
import '../screens/subscriptions_screen.dart';
import 'api_config.dart';
import 'app_language.dart';
import 'app_theme.dart';

class AppDialogs {
  /// Show an auto-dismissing modal popup without buttons that disappears automatically in 2 seconds.
  static void showToastModal(
    BuildContext context, {
    required String message,
    String? title,
    IconData icon = Icons.check_circle_rounded,
    Color iconColor = const Color(0xFF10B981),
    Color? iconBgColor,
    int durationSeconds = 2,
  }) {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) {
        Future.delayed(Duration(seconds: durationSeconds), () {
          if (dialogContext.mounted && Navigator.canPop(dialogContext)) {
            Navigator.pop(dialogContext);
          }
        });

        final bg = AppTheme.surface(dialogContext);
        final titleColor = AppTheme.textPrimary(dialogContext);
        final msgColor = AppTheme.textSecondary(dialogContext);
        final defaultIconBg = iconColor.withValues(alpha: 0.15);

        return Dialog(
          backgroundColor: Colors.transparent,
          elevation: 0,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: AppTheme.isDark(dialogContext) ? 0.4 : 0.15),
                  blurRadius: 20,
                  offset: const Offset(0, 4),
                ),
              ],
              border: Border.all(color: AppTheme.border(dialogContext)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: iconBgColor ?? defaultIconBg,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, color: iconColor, size: 32),
                ),
                if (title != null && title.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: titleColor,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
                const SizedBox(height: 8),
                Text(
                  message,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: msgColor,
                    height: 1.3,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// Show a beautiful success or info modal popup.
  static void showSuccessModal(
    BuildContext context, {
    required String title,
    required String message,
    IconData icon = Icons.check_circle_rounded,
    Color iconColor = const Color(0xFF10B981),
  }) {
    showDialog(
      context: context,
      builder: (dialogContext) {
        final titleColor = AppTheme.textPrimary(dialogContext);
        final msgColor = AppTheme.textSecondary(dialogContext);

        return AlertDialog(
          backgroundColor: AppTheme.surface(dialogContext),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: BorderSide(color: AppTheme.border(dialogContext)),
          ),
          contentPadding: const EdgeInsets.all(24),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: iconColor, size: 40),
              ),
              const SizedBox(height: 16),
              Text(
                title,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: titleColor,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                message,
                style: TextStyle(fontSize: 14, color: msgColor),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 44,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primary(dialogContext),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
                    elevation: 0,
                  ),
                  onPressed: () => Navigator.pop(dialogContext),
                  child: Text(
                    dialogContext.tr('ok'),
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  /// Show Login Required modal popup with direct navigation to LoginScreen.
  static void showLoginRequiredModal(
    BuildContext context, {
    required String message,
    VoidCallback? onLoginSuccess,
  }) {
    showDialog(
      context: context,
      builder: (dialogContext) {
        final titleColor = AppTheme.textPrimary(dialogContext);
        final msgColor = AppTheme.textSecondary(dialogContext);

        return AlertDialog(
          backgroundColor: AppTheme.surface(dialogContext),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: BorderSide(color: AppTheme.border(dialogContext)),
          ),
          contentPadding: const EdgeInsets.all(24),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.orange.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.lock_outline_rounded, color: Colors.orange, size: 40),
              ),
              const SizedBox(height: 16),
              Text(
                dialogContext.tr('sign_in_required'),
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: titleColor,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                message,
                style: TextStyle(fontSize: 14, color: msgColor),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
                        side: BorderSide(color: AppTheme.border(dialogContext)),
                      ),
                      onPressed: () => Navigator.pop(dialogContext),
                      child: Text(dialogContext.tr('cancel'), style: TextStyle(color: AppTheme.textSecondary(dialogContext))),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.primary(dialogContext),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
                        elevation: 0,
                      ),
                      onPressed: () async {
                        Navigator.pop(dialogContext);
                        final result = await Navigator.push(
                          context,
                          MaterialPageRoute(builder: (context) => const LoginScreen()),
                        );
                        if (result == true && onLoginSuccess != null) {
                          onLoginSuccess();
                        }
                      },
                      child: Text(dialogContext.tr('login'), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  /// Show a modal dialog prompting the user to enable a system setting or permission.
  static Future<void> showPermissionActionModal(
    BuildContext context, {
    required String title,
    required String message,
    required String actionLabel,
    required String cancelLabel,
    IconData icon = Icons.location_on_rounded,
    Color iconColor = const Color(0xFF094943),
    required Future<void> Function() onAction,
  }) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        final titleColor = AppTheme.textPrimary(dialogContext);
        final msgColor = AppTheme.textSecondary(dialogContext);

        return AlertDialog(
          backgroundColor: AppTheme.surface(dialogContext),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: BorderSide(color: AppTheme.border(dialogContext)),
          ),
          contentPadding: const EdgeInsets.all(24),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: iconColor, size: 40),
              ),
              const SizedBox(height: 16),
              Text(
                title,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: titleColor,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                message,
                style: TextStyle(fontSize: 14, color: msgColor, height: 1.35),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
                        side: BorderSide(color: AppTheme.border(dialogContext)),
                      ),
                      onPressed: () => Navigator.pop(dialogContext),
                      child: Text(
                        cancelLabel,
                        style: TextStyle(color: AppTheme.textSecondary(dialogContext)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.primary(dialogContext),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
                        elevation: 0,
                      ),
                      onPressed: () async {
                        Navigator.pop(dialogContext);
                        await onAction();
                      },
                      child: Text(
                        actionLabel,
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  /// Show popup prompting user to subscribe or upgrade plan, and navigate to SubscriptionsScreen.
  static Future<void> showSubscriptionRequiredModal(
    BuildContext context, {
    required String message,
    bool isNoSubscription = false,
    String? planTitle,
    int used = 0,
    int limit = 0,
    VoidCallback? onReturnedFromSubscriptions,
  }) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        final titleColor = AppTheme.textPrimary(dialogContext);
        final msgColor = AppTheme.textSecondary(dialogContext);
        final primaryDark = AppTheme.primary(dialogContext);

        return AlertDialog(
          backgroundColor: AppTheme.surface(dialogContext),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: BorderSide(color: AppTheme.border(dialogContext)),
          ),
          contentPadding: const EdgeInsets.all(24),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: primaryDark.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.workspace_premium_rounded,
                  color: primaryDark,
                  size: 40,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                isNoSubscription
                    ? dialogContext.tr('subscription_required')
                    : dialogContext.tr('plan_limit_reached'),
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: titleColor,
                ),
                textAlign: TextAlign.center,
              ),
              if (planTitle != null && planTitle.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  AppLanguage.translateSubscriptionTitle(planTitle),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: primaryDark,
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Text(
                message,
                style: TextStyle(fontSize: 13.5, color: msgColor, height: 1.4),
                textAlign: TextAlign.center,
              ),
              if (!isNoSubscription && limit > 0) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF3C7),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    context.trParams('used_of_limit', {'used': '$used', 'limit': '$limit'}),
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF92400E),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
                        side: BorderSide(color: AppTheme.border(dialogContext)),
                      ),
                      onPressed: () => Navigator.pop(dialogContext),
                      child: Text(
                        dialogContext.tr('cancel'),
                        style: TextStyle(color: AppTheme.textSecondary(dialogContext)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primaryDark,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
                        elevation: 0,
                      ),
                      onPressed: () async {
                        Navigator.pop(dialogContext);
                        await Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const SubscriptionsScreen()),
                        );
                        onReturnedFromSubscriptions?.call();
                      },
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          isNoSubscription
                              ? dialogContext.tr('subscribe_now')
                              : dialogContext.tr('upgrade_plan'),
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  /// Show admin announcement / warning / important update modal on homepage.
  static Future<void> showAnnouncementModal(
    BuildContext context, {
    required AnnouncementModel announcement,
    required Future<bool> Function() onAcknowledge,
  }) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: announcement.isDismissible,
      builder: (dialogContext) {
        bool isSubmitting = false;
        String? errorMessage;

        return StatefulBuilder(
          builder: (dialogContext, setModalState) {
            final accent = announcement.accentColor;
            final secondaryAccent = announcement.secondaryAccentColor;
            final surfaceColor = AppTheme.surface(dialogContext);
            final bodyColor = AppTheme.textSecondary(dialogContext);

            Future<void> handleAcknowledge({String? actionUrl}) async {
              if (isSubmitting) return;
              setModalState(() {
                isSubmitting = true;
                errorMessage = null;
              });

              final ok = await onAcknowledge();
              if (!dialogContext.mounted) return;

              if (!ok) {
                setModalState(() {
                  isSubmitting = false;
                  errorMessage = dialogContext.tr('announcement_ack_failed');
                });
                return;
              }

              Navigator.pop(dialogContext);

              if (actionUrl != null && actionUrl.isNotEmpty && context.mounted) {
                final normalized = actionUrl.trim();
                if (normalized == '/subscriptions' || normalized.endsWith('/subscriptions')) {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const SubscriptionsScreen()),
                  );
                } else {
                  final resolved = ApiConfig.resolveWebUrl(normalized);
                  final uri = Uri.tryParse(resolved);
                  if (uri != null) {
                    await launchUrl(uri, mode: LaunchMode.externalApplication);
                  }
                }
              }
            }

            return PopScope(
              canPop: announcement.isDismissible,
              child: Dialog(
                backgroundColor: surfaceColor,
                insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                  side: BorderSide(color: AppTheme.border(dialogContext)),
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      padding: const EdgeInsets.fromLTRB(20, 18, 16, 18),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [secondaryAccent, accent],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Icon(announcement.iconData, color: Colors.white, size: 24),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.22),
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
                                  ),
                                  child: Text(
                                    AppLanguage.translateAnnouncementBadge(
                                      announcement.type,
                                      announcement.displayBadge,
                                    ).toUpperCase(),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 0.6,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  announcement.title,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800,
                                    height: 1.25,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (announcement.isDismissible)
                            IconButton(
                              onPressed: isSubmitting ? null : () => Navigator.pop(dialogContext),
                              icon: const Icon(Icons.close_rounded, color: Colors.white),
                              tooltip: dialogContext.tr('close'),
                            ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxHeight: 260),
                            child: SingleChildScrollView(
                              child: Text(
                                announcement.message,
                                style: TextStyle(
                                  fontSize: 14,
                                  color: bodyColor,
                                  height: 1.5,
                                ),
                              ),
                            ),
                          ),
                          if (errorMessage != null) ...[
                            const SizedBox(height: 12),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFEE2E2),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: const Color(0xFFFCA5A5)),
                              ),
                              child: Text(
                                errorMessage!,
                                style: const TextStyle(
                                  color: Color(0xFFB91C1C),
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: 18),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              if (announcement.actionLabel != null &&
                                  announcement.actionUrl != null) ...[
                                Expanded(
                                  child: OutlinedButton(
                                    style: OutlinedButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(vertical: 12),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                      side: BorderSide(color: AppTheme.border(dialogContext)),
                                    ),
                                    onPressed: isSubmitting
                                        ? null
                                        : () => handleAcknowledge(actionUrl: announcement.actionUrl),
                                    child: Text(
                                      announcement.actionLabel!,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: AppTheme.textPrimary(dialogContext),
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                              ],
                              Expanded(
                                child: ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: accent,
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(vertical: 12),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    elevation: 0,
                                  ),
                                  onPressed: isSubmitting ? null : () => handleAcknowledge(),
                                  child: isSubmitting
                                      ? const SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: Colors.white,
                                          ),
                                        )
                                      : Text(
                                          AppLanguage.translateAnnouncementOk(announcement.okButtonText),
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 14,
                                          ),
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
              ),
            );
          },
        );
      },
    );
  }
}
