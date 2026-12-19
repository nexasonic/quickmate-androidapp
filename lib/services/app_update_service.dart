import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/api_config.dart';
import '../core/api_service.dart';
import '../core/app_language.dart';
import '../core/app_theme.dart';

class AppVersionConfig {
  final int minVersionCode;
  final int latestVersionCode;
  final bool forceUpdateEnabled;
  final bool softUpdateEnabled;
  final String playStoreUrl;

  const AppVersionConfig({
    this.minVersionCode = 1,
    this.latestVersionCode = 1,
    this.forceUpdateEnabled = true,
    this.softUpdateEnabled = true,
    this.playStoreUrl = 'https://play.google.com/store/apps/details?id=com.nexasonic.quickmate',
  });

  factory AppVersionConfig.fromJson(Map<String, dynamic> json) {
    final rawUrl = json['play_store_url']?.toString().trim() ?? '';
    return AppVersionConfig(
      minVersionCode: (json['min_version_code'] as num?)?.toInt() ?? 1,
      latestVersionCode: (json['latest_version_code'] as num?)?.toInt() ?? 1,
      forceUpdateEnabled: json['force_update_enabled'] != false,
      softUpdateEnabled: json['soft_update_enabled'] != false,
      playStoreUrl: rawUrl.isNotEmpty
          ? rawUrl
          : 'https://play.google.com/store/apps/details?id=com.nexasonic.quickmate',
    );
  }
}

class AppUpdateDecision {
  final AppVersionConfig config;
  final int installedVersionCode;
  final bool requiresForceUpdate;
  final bool hasOptionalUpdate;

  const AppUpdateDecision({
    required this.config,
    required this.installedVersionCode,
    required this.requiresForceUpdate,
    required this.hasOptionalUpdate,
  });

  bool get shouldPrompt => requiresForceUpdate || hasOptionalUpdate;
  int get targetVersionCode =>
      requiresForceUpdate ? config.minVersionCode : config.latestVersionCode;
}

class AppUpdateService {
  static bool _isChecking = false;
  static bool _isDialogShowing = false;
  static int? _dismissedSoftVersionCode;

  /// Optional test overrides so unit/widget tests don't hit native platform channels.
  @visibleForTesting
  static Future<int> Function()? buildNumberOverride;

  @visibleForTesting
  static Future<String> Function()? packageNameOverride;

  @visibleForTesting
  static Future<bool> Function(Uri uri)? urlLauncherOverride;

  @visibleForTesting
  static Future<AppVersionConfig?> Function()? configFetcherOverride;

  @visibleForTesting
  static void resetForTest() {
    _isChecking = false;
    _isDialogShowing = false;
    _dismissedSoftVersionCode = null;
    buildNumberOverride = null;
    packageNameOverride = null;
    urlLauncherOverride = null;
    configFetcherOverride = null;
  }

  static Future<int?> getInstalledBuildNumber() async {
    if (buildNumberOverride != null) {
      return await buildNumberOverride!();
    }
    try {
      final info = await PackageInfo.fromPlatform();
      return int.tryParse(info.buildNumber.trim());
    } catch (_) {
      return null;
    }
  }

  static Future<String> _getPackageName() async {
    if (packageNameOverride != null) {
      return await packageNameOverride!();
    }
    try {
      final info = await PackageInfo.fromPlatform();
      if (info.packageName.trim().isNotEmpty) {
        return info.packageName.trim();
      }
    } catch (_) {}
    return 'com.nexasonic.quickmate';
  }

  static Future<AppVersionConfig?> fetchRemoteConfig() async {
    if (configFetcherOverride != null) {
      return await configFetcherOverride!();
    }
    final res = await ApiService.get(ApiConfig.appConfig, withAuth: false);
    if (res.success && res.data is Map<String, dynamic>) {
      final data = res.data as Map<String, dynamic>;
      final rawVersion = data['app_version'];
      if (rawVersion is Map<String, dynamic>) {
        return AppVersionConfig.fromJson(rawVersion);
      }
    }
    return null;
  }

  static AppUpdateDecision evaluate({
    required AppVersionConfig config,
    required int installedVersionCode,
  }) {
    final requiresForceUpdate =
        config.forceUpdateEnabled && installedVersionCode < config.minVersionCode;
    final hasOptionalUpdate = !requiresForceUpdate &&
        config.softUpdateEnabled &&
        installedVersionCode < config.latestVersionCode;

    return AppUpdateDecision(
      config: config,
      installedVersionCode: installedVersionCode,
      requiresForceUpdate: requiresForceUpdate,
      hasOptionalUpdate: hasOptionalUpdate,
    );
  }

  /// Checks installed build number against remote version policy and prompts when outdated.
  static Future<void> checkForUpdate(
    BuildContext context, {
    Map<String, dynamic>? appVersionPayload,
  }) async {
    if (_isChecking || _isDialogShowing) return;
    _isChecking = true;
    try {
      final installedBuild = await getInstalledBuildNumber();
      if (installedBuild == null || installedBuild <= 0) return;

      final config = appVersionPayload != null
          ? AppVersionConfig.fromJson(appVersionPayload)
          : await fetchRemoteConfig();
      if (config == null || !context.mounted) return;

      final decision = evaluate(
        config: config,
        installedVersionCode: installedBuild,
      );
      if (!decision.shouldPrompt) return;

      if (!decision.requiresForceUpdate &&
          _dismissedSoftVersionCode == decision.config.latestVersionCode) {
        return;
      }

      if (!context.mounted) return;
      await _showUpdateDialog(context, decision);
    } finally {
      _isChecking = false;
    }
  }

  static Future<void> _showUpdateDialog(
    BuildContext context,
    AppUpdateDecision decision,
  ) async {
    if (_isDialogShowing || !context.mounted) return;
    _isDialogShowing = true;
    try {
      final isForced = decision.requiresForceUpdate;
      await showDialog<void>(
        context: context,
        barrierDismissible: !isForced,
        builder: (dialogContext) {
          final Color primaryColor = isForced
              ? Colors.deepOrange
              : AppTheme.primary(dialogContext);
          return PopScope(
            canPop: !isForced,
            child: AlertDialog(
              backgroundColor: AppTheme.surface(dialogContext),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
              contentPadding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
              title: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: primaryColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      isForced ? Icons.system_update_rounded : Icons.new_releases_rounded,
                      color: primaryColor,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      dialogContext.tr(
                        isForced ? 'update_required_title' : 'update_available_title',
                      ),
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textPrimary(dialogContext),
                      ),
                    ),
                  ),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    dialogContext.tr(
                      isForced ? 'force_update_desc' : 'optional_update_desc',
                    ),
                    style: TextStyle(
                      fontSize: 13.5,
                      height: 1.45,
                      color: AppTheme.textSecondary(dialogContext),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                    decoration: BoxDecoration(
                      color: primaryColor.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: primaryColor.withValues(alpha: 0.25)),
                    ),
                    child: Text(
                      dialogContext.trParams('version_progress_meta', {
                        'current': '${decision.installedVersionCode}',
                        'target': '${decision.targetVersionCode}',
                      }),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: primaryColor,
                      ),
                    ),
                  ),
                ],
              ),
              actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
              actions: [
                if (!isForced)
                  TextButton(
                    onPressed: () {
                      _dismissedSoftVersionCode = decision.config.latestVersionCode;
                      Navigator.of(dialogContext).pop();
                    },
                    child: Text(
                      dialogContext.tr('update_later'),
                      style: TextStyle(color: AppTheme.textSecondary(dialogContext)),
                    ),
                  ),
                ElevatedButton.icon(
                  onPressed: () async {
                    final opened = await openPlayStore(decision.config.playStoreUrl);
                    if (!opened && dialogContext.mounted) {
                      ScaffoldMessenger.of(dialogContext).showSnackBar(
                        SnackBar(
                          content: Text(dialogContext.tr('unable_open_store')),
                          backgroundColor: Colors.redAccent,
                        ),
                      );
                    } else if (!isForced && dialogContext.mounted) {
                      Navigator.of(dialogContext).pop();
                    }
                  },
                  icon: const Icon(Icons.shop_rounded, size: 18),
                  label: Text(dialogContext.tr('update_now')),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryColor,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      );
    } finally {
      _isDialogShowing = false;
    }
  }

  static Future<bool> openPlayStore(String playStoreUrl) async {
    final pkgFromUrl = Uri.tryParse(playStoreUrl)?.queryParameters['id']?.trim() ?? '';
    final packageId = pkgFromUrl.isNotEmpty ? pkgFromUrl : await _getPackageName();
    final marketUri = Uri.parse('market://details?id=$packageId');
    final webUri = Uri.tryParse(playStoreUrl) ??
        Uri.parse('https://play.google.com/store/apps/details?id=$packageId');

    if (urlLauncherOverride != null) {
      if (await urlLauncherOverride!(marketUri)) return true;
      return await urlLauncherOverride!(webUri);
    }

    try {
      if (await canLaunchUrl(marketUri) &&
          await launchUrl(marketUri, mode: LaunchMode.externalApplication)) {
        return true;
      }
    } catch (_) {}

    try {
      if (await launchUrl(webUri, mode: LaunchMode.externalApplication)) {
        return true;
      }
    } catch (_) {}

    try {
      return await launchUrl(webUri, mode: LaunchMode.platformDefault);
    } catch (_) {
      return false;
    }
  }
}
