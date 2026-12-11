import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import '../core/app_dialogs.dart';
import '../core/app_language.dart';
import '../core/app_theme.dart';
import '../core/storage_service.dart';
import '../services/auth_service.dart';
import '../services/presence_service.dart';
import '../services/profile_service.dart';
import 'blocked_users_screen.dart';

class PrivacySettingsScreen extends StatefulWidget {
  const PrivacySettingsScreen({super.key});

  @override
  State<PrivacySettingsScreen> createState() => _PrivacySettingsScreenState();
}

class _PrivacySettingsScreenState extends State<PrivacySettingsScreen> with WidgetsBindingObserver {
  late bool _showLocation;
  late bool _showPhone;
  late bool _showWhatsapp;
  late bool _showSocialLinks;
  late bool _allowMessages;
  LocationPermission? _locationPermission;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadLocalPrivacy();
    _syncFromServer();
    _refreshLocationPermission();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshLocationPermission();
    }
  }

  void _loadLocalPrivacy() {
    _showLocation = StorageService.getPrivacyShowLocation();
    _showPhone = StorageService.getPrivacyShowPhone();
    _showWhatsapp = StorageService.getPrivacyShowWhatsapp();
    _showSocialLinks = StorageService.getPrivacyShowSocialLinks();
    _allowMessages = StorageService.getPrivacyAllowMessages();
  }

  Future<void> _syncFromServer() async {
    if (!AuthService.isLoggedIn()) return;
    await ProfileService.fetchUserProfile();
    if (!mounted) return;
    setState(() {
      _loadLocalPrivacy();
    });
  }

  Future<void> _refreshLocationPermission() async {
    final status = await PresenceService.getLocationPermissionStatus();
    if (!mounted) return;
    setState(() {
      _locationPermission = status;
    });
  }

  Widget _buildSectionHeader(String title, BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.bold,
          color: AppTheme.textSecondary(context),
        ),
      ),
    );
  }

  Widget _buildCardGroup(BuildContext context, List<Widget> children) {
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.surface(context),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: AppTheme.isDark(context) ? 0.2 : 0.03),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
        border: Border.all(color: AppTheme.border(context)),
      ),
      child: Material(
        type: MaterialType.transparency,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: Column(children: children),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final primaryDark = AppTheme.primary(context);

    return Scaffold(
      backgroundColor: AppTheme.background(context),
      appBar: AppBar(
        backgroundColor: AppTheme.appBarBg(context),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: Colors.white, size: 26),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          context.tr('privacy_location'),
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: _syncFromServer,
        color: primaryDark,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Contact Privacy Controls (Default Phone & WhatsApp OFF, Social Links ON)
              _buildSectionHeader(context.tr('contact_privacy_section'), context),
              _buildCardGroup(context, [
                SwitchListTile(
                  secondary: Icon(Icons.call_outlined, color: primaryDark),
                  title: Text(
                    context.tr('show_phone_number'),
                    style: TextStyle(fontWeight: FontWeight.bold, color: AppTheme.textPrimary(context)),
                  ),
                  subtitle: Text(
                    context.tr('show_phone_desc'),
                    style: TextStyle(color: AppTheme.textSecondary(context)),
                  ),
                  value: _showPhone,
                  activeTrackColor: primaryDark,
                  onChanged: (val) async {
                    setState(() => _showPhone = val);
                    await StorageService.savePrivacyShowPhone(val);
                    if (AuthService.isLoggedIn()) {
                      await ProfileService.updateProfile(showPhone: val);
                    }
                  },
                ),
                Divider(height: 1, indent: 56, color: AppTheme.divider(context)),
                SwitchListTile(
                  secondary: Icon(Icons.chat_outlined, color: primaryDark),
                  title: Text(
                    context.tr('show_whatsapp_number'),
                    style: TextStyle(fontWeight: FontWeight.bold, color: AppTheme.textPrimary(context)),
                  ),
                  subtitle: Text(
                    context.tr('show_whatsapp_desc'),
                    style: TextStyle(color: AppTheme.textSecondary(context)),
                  ),
                  value: _showWhatsapp,
                  activeTrackColor: primaryDark,
                  onChanged: (val) async {
                    setState(() => _showWhatsapp = val);
                    await StorageService.savePrivacyShowWhatsapp(val);
                    if (AuthService.isLoggedIn()) {
                      await ProfileService.updateProfile(showWhatsapp: val);
                    }
                  },
                ),
                Divider(height: 1, indent: 56, color: AppTheme.divider(context)),
                SwitchListTile(
                  secondary: Icon(Icons.link_rounded, color: primaryDark),
                  title: Text(
                    context.tr('show_social_links'),
                    style: TextStyle(fontWeight: FontWeight.bold, color: AppTheme.textPrimary(context)),
                  ),
                  subtitle: Text(
                    context.tr('show_social_links_desc'),
                    style: TextStyle(color: AppTheme.textSecondary(context)),
                  ),
                  value: _showSocialLinks,
                  activeTrackColor: primaryDark,
                  onChanged: (val) async {
                    setState(() => _showSocialLinks = val);
                    await StorageService.savePrivacyShowSocialLinks(val);
                    if (AuthService.isLoggedIn()) {
                      await ProfileService.updateProfile(showSocialLinks: val);
                    }
                  },
                ),
              ]),
              const SizedBox(height: 20),

              // Location & Visibility
              _buildSectionHeader(context.tr('location_visibility_section'), context),
              _buildCardGroup(context, [
                SwitchListTile(
                  secondary: Icon(Icons.location_on_outlined, color: primaryDark),
                  title: Text(
                    context.tr('show_location_nearby'),
                    style: TextStyle(fontWeight: FontWeight.bold, color: AppTheme.textPrimary(context)),
                  ),
                  subtitle: Text(
                    context.tr('show_location_desc'),
                    style: TextStyle(color: AppTheme.textSecondary(context)),
                  ),
                  value: _showLocation,
                  activeTrackColor: primaryDark,
                  onChanged: (val) async {
                    setState(() => _showLocation = val);
                    int pausedCount = 0;
                    if (AuthService.isLoggedIn()) {
                      final res = await ProfileService.updateProfile(showLocation: val);
                      if (!res.success) {
                        if (mounted) {
                          setState(() => _showLocation = !val);
                          await StorageService.savePrivacyShowLocation(!val);
                          if (context.mounted) {
                            AppDialogs.showToastModal(
                              context,
                              message: res.message.isNotEmpty ? res.message : context.tr('failed_update_privacy'),
                              icon: Icons.error_outline_rounded,
                              iconColor: Colors.redAccent,
                              iconBgColor: const Color(0xFFFEE2E2),
                            );
                          }
                        }
                        return;
                      }
                      if (res.data is Map<String, dynamic>) {
                        final rawPaused = (res.data as Map<String, dynamic>)['paused_live_works_count'];
                        pausedCount = rawPaused is int ? rawPaused : int.tryParse(rawPaused?.toString() ?? '0') ?? 0;
                      }
                    }
                    await StorageService.savePrivacyShowLocation(val);
                    if (!val && context.mounted) {
                      final msg = pausedCount > 0
                          ? '${context.tr('location_disabled_alert_desc')} ${context.trParams('live_works_paused_notice', {'count': pausedCount.toString()})}'
                          : context.tr('location_disabled_alert_desc');
                      AppDialogs.showSuccessModal(
                        context,
                        title: context.tr('location_disabled_alert_title'),
                        message: msg,
                        icon: Icons.location_off_rounded,
                        iconColor: const Color(0xFFF59E0B),
                      );
                    }
                  },
                ),
                Divider(height: 1, indent: 56, color: AppTheme.divider(context)),
                ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppTheme.isDark(context)
                          ? primaryDark.withValues(alpha: 0.2)
                          : primaryDark.withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.my_location_rounded, color: primaryDark, size: 20),
                  ),
                  title: Text(
                    context.tr('background_location_title'),
                    style: TextStyle(fontWeight: FontWeight.bold, color: AppTheme.textPrimary(context)),
                  ),
                  subtitle: Text(
                    _locationPermission == LocationPermission.always
                        ? context.tr('background_location_enabled_desc')
                        : (_locationPermission == LocationPermission.whileInUse
                            ? context.tr('background_location_while_in_use_desc')
                            : context.tr('background_location_denied_desc')),
                    style: TextStyle(color: AppTheme.textSecondary(context)),
                  ),
                  trailing: Icon(Icons.chevron_right_rounded, color: AppTheme.textSecondary(context)),
                  onTap: () async {
                    if (_locationPermission == LocationPermission.whileInUse) {
                      await PresenceService.promptBackgroundLocationIfNeeded(
                        context: context,
                        forcePrompt: true,
                      );
                    } else {
                      await PresenceService.openDeviceAppSettings();
                    }
                    await _refreshLocationPermission();
                  },
                ),
              ]),
              const SizedBox(height: 20),

              // Messaging & Safety
              _buildSectionHeader(context.tr('messaging_safety_section'), context),
              _buildCardGroup(context, [
                SwitchListTile(
                  secondary: Icon(Icons.mark_chat_read_outlined, color: primaryDark),
                  title: Text(
                    context.tr('allow_messages'),
                    style: TextStyle(fontWeight: FontWeight.bold, color: AppTheme.textPrimary(context)),
                  ),
                  subtitle: Text(
                    context.tr('allow_messages_desc'),
                    style: TextStyle(color: AppTheme.textSecondary(context)),
                  ),
                  value: _allowMessages,
                  activeTrackColor: primaryDark,
                  onChanged: (val) async {
                    setState(() => _allowMessages = val);
                    await StorageService.savePrivacyAllowMessages(val);
                    if (AuthService.isLoggedIn()) {
                      await ProfileService.updateProfile(allowMessages: val);
                    }
                  },
                ),
                Divider(height: 1, indent: 56, color: AppTheme.divider(context)),
                ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppTheme.isDark(context)
                          ? primaryDark.withValues(alpha: 0.2)
                          : primaryDark.withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.block_rounded, color: primaryDark, size: 20),
                  ),
                  title: Text(
                    context.tr('blocked_users'),
                    style: TextStyle(fontWeight: FontWeight.bold, color: AppTheme.textPrimary(context)),
                  ),
                  subtitle: Text(
                    context.tr('blocked_users_desc'),
                    style: TextStyle(color: AppTheme.textSecondary(context)),
                  ),
                  trailing: Icon(Icons.chevron_right_rounded, color: AppTheme.textSecondary(context)),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (context) => const BlockedUsersScreen()),
                    );
                  },
                ),
              ]),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}
