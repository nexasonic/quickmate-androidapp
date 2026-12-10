import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../chat_detail_screen.dart';
import '../core/api_config.dart';
import '../core/app_language.dart';
import '../core/storage_service.dart';
import '../models/chat_model.dart';
import 'auth_service.dart';
import 'chat_service.dart';

class ChatNotificationTarget {
  final int conversationId;
  final int otherUserId;
  final String otherUserName;
  final String? otherUserAvatar;
  final bool isOnline;
  final String? lastSeen;
  final bool isBlocked;
  final bool blockedByMe;
  final int? blockedById;

  const ChatNotificationTarget({
    required this.conversationId,
    required this.otherUserId,
    required this.otherUserName,
    this.otherUserAvatar,
    this.isOnline = false,
    this.lastSeen,
    this.isBlocked = false,
    this.blockedByMe = false,
    this.blockedById,
  });
}

class ChatNotificationService {
  static final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

  static const String channelSoundAndVibrate = 'quickmate_chat_sound_vibrate';
  static const String channelSoundOnly = 'quickmate_chat_sound_only';
  static const String channelVibrateOnly = 'quickmate_chat_vibrate_only';
  static const String channelSilent = 'quickmate_chat_silent';

  static final Int64List _defaultVibrationPattern = Int64List.fromList([0, 250, 120, 250]);

  static Timer? _notificationTimer;
  static final Map<int, String> _lastKnownMessageFingerprints = {};
  static bool _hasLoadedPersistedFingerprints = false;
  static bool _isChecking = false;

  static FlutterLocalNotificationsPlugin? _pluginInstance;
  static FlutterLocalNotificationsPlugin get _localNotificationsPlugin =>
      _pluginInstance ??= FlutterLocalNotificationsPlugin();

  static bool _isInitialized = false;
  static bool _hasRequestedPermissions = false;
  static bool _isAppNavigationReady = false;
  static String? _pendingNotificationPayload;

  // Active chat session tracking to avoid notifying for the current open chat screen
  static int? activeConversationId;
  static int? activeTargetUserId;

  @visibleForTesting
  static Future<void> Function(
    ConversationModel conversation, {
    required bool soundEnabled,
    required bool vibrateEnabled,
  })? notificationDispatcherOverride;

  static bool get hasPendingNotification =>
      _pendingNotificationPayload != null && _pendingNotificationPayload!.isNotEmpty;

  static String channelIdForSettings({
    required bool soundEnabled,
    required bool vibrateEnabled,
  }) {
    if (soundEnabled && vibrateEnabled) return channelSoundAndVibrate;
    if (soundEnabled) return channelSoundOnly;
    if (vibrateEnabled) return channelVibrateOnly;
    return channelSilent;
  }

  static String _channelNameForSettings({
    required bool soundEnabled,
    required bool vibrateEnabled,
  }) {
    final base = AppLanguage.trCode('chat_notif_channel_name');
    if (soundEnabled && vibrateEnabled) return base;
    if (soundEnabled) return '$base ${AppLanguage.trCode('channel_tone_suffix')}';
    if (vibrateEnabled) return '$base ${AppLanguage.trCode('channel_vibrate_suffix')}';
    return '$base ${AppLanguage.trCode('channel_silent_suffix')}';
  }

  static NotificationDetails buildNotificationDetails({
    required bool soundEnabled,
    required bool vibrateEnabled,
  }) {
    final channelId = channelIdForSettings(
      soundEnabled: soundEnabled,
      vibrateEnabled: vibrateEnabled,
    );
    final channelName = _channelNameForSettings(
      soundEnabled: soundEnabled,
      vibrateEnabled: vibrateEnabled,
    );

    final Importance importance;
    final Priority priority;
    if (soundEnabled) {
      importance = Importance.max;
      priority = Priority.high;
    } else if (vibrateEnabled) {
      importance = Importance.high;
      priority = Priority.high;
    } else {
      importance = Importance.defaultImportance;
      priority = Priority.defaultPriority;
    }

    final androidDetails = AndroidNotificationDetails(
      channelId,
      channelName,
      channelDescription: AppLanguage.trCode('chat_notif_channel_desc'),
      importance: importance,
      priority: priority,
      playSound: soundEnabled,
      enableVibration: vibrateEnabled,
      vibrationPattern: vibrateEnabled ? _defaultVibrationPattern : null,
      silent: !soundEnabled && !vibrateEnabled,
      category: AndroidNotificationCategory.message,
      visibility: NotificationVisibility.public,
      icon: '@mipmap/ic_launcher',
    );

    final iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBanner: true,
      presentList: true,
      presentBadge: true,
      presentSound: soundEnabled,
    );

    return NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );
  }

  static String encodePayload(ConversationModel conversation) {
    return jsonEncode({
      'conversation_id': conversation.id,
      'other_user_id': conversation.otherUserId,
      'other_user_name': conversation.otherUserName,
      'other_user_avatar': conversation.otherUserAvatar ?? '',
      'is_online': conversation.isOnline,
      'last_seen': conversation.lastSeen ?? '',
      'is_blocked': conversation.isBlocked,
      'blocked_by_me': conversation.blockedByMe,
      if (conversation.blockedById != null) 'blocked_by_id': conversation.blockedById,
    });
  }

  static ChatNotificationTarget? parsePayload(String? payload) {
    if (payload == null || payload.trim().isEmpty) return null;
    final trimmed = payload.trim();

    if (trimmed.startsWith('{')) {
      try {
        final map = jsonDecode(trimmed);
        if (map is Map<String, dynamic>) {
          final convoIdRaw = map['conversation_id'];
          final otherUserIdRaw = map['other_user_id'];
          final convoId = convoIdRaw is int ? convoIdRaw : int.tryParse(convoIdRaw?.toString() ?? '');
          final otherUserId = otherUserIdRaw is int
              ? otherUserIdRaw
              : int.tryParse(otherUserIdRaw?.toString() ?? '');
          if (convoId == null || otherUserId == null) return null;

          final blockedByRaw = map['blocked_by_id'];
          final blockedById = blockedByRaw is int
              ? blockedByRaw
              : int.tryParse(blockedByRaw?.toString() ?? '');
          final name = map['other_user_name']?.toString().trim();
          final avatar = map['other_user_avatar']?.toString().trim();
          final lastSeen = map['last_seen']?.toString().trim();

          return ChatNotificationTarget(
            conversationId: convoId,
            otherUserId: otherUserId,
            otherUserName: (name != null && name.isNotEmpty)
                ? name
                : AppLanguage.trCode('user_fallback'),
            otherUserAvatar: (avatar != null && avatar.isNotEmpty) ? avatar : null,
            isOnline: map['is_online'] == true || map['is_online'] == 1,
            lastSeen: (lastSeen != null && lastSeen.isNotEmpty) ? lastSeen : null,
            isBlocked: map['is_blocked'] == true || map['is_blocked'] == 1,
            blockedByMe: map['blocked_by_me'] == true || map['blocked_by_me'] == 1,
            blockedById: blockedById,
          );
        }
      } catch (_) {
        return null;
      }
    }

    // Legacy pipe-delimited fallback: "convoId|otherUserId|otherUserName"
    final parts = trimmed.split('|');
    if (parts.length >= 3) {
      final convoId = int.tryParse(parts[0]);
      final otherUserId = int.tryParse(parts[1]);
      if (convoId != null && otherUserId != null) {
        final name = parts.sublist(2).join('|').trim();
        return ChatNotificationTarget(
          conversationId: convoId,
          otherUserId: otherUserId,
          otherUserName: name.isNotEmpty ? name : AppLanguage.trCode('user_fallback'),
        );
      }
    }

    return null;
  }

  static String buildMessageFingerprint(ConversationModel conversation) {
    if (conversation.lastMessageId != null) {
      return 'id:${conversation.lastMessageId}';
    }
    return '${conversation.lastMessageTime ?? ''}|${conversation.unreadCount}|${conversation.lastMessageBody ?? ''}';
  }

  static Future<void> _ensureAndroidChannelsCreated(
    FlutterLocalNotificationsPlugin plugin,
  ) async {
    final androidPlugin = plugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    if (androidPlugin == null) return;

    final desc = AppLanguage.trCode('chat_notif_channel_desc');
    final channels = [
      AndroidNotificationChannel(
        channelSoundAndVibrate,
        _channelNameForSettings(soundEnabled: true, vibrateEnabled: true),
        description: desc,
        importance: Importance.max,
        playSound: true,
        enableVibration: true,
        vibrationPattern: _defaultVibrationPattern,
      ),
      AndroidNotificationChannel(
        channelSoundOnly,
        _channelNameForSettings(soundEnabled: true, vibrateEnabled: false),
        description: desc,
        importance: Importance.max,
        playSound: true,
        enableVibration: false,
      ),
      AndroidNotificationChannel(
        channelVibrateOnly,
        _channelNameForSettings(soundEnabled: false, vibrateEnabled: true),
        description: desc,
        importance: Importance.high,
        playSound: false,
        enableVibration: true,
        vibrationPattern: _defaultVibrationPattern,
      ),
      AndroidNotificationChannel(
        channelSilent,
        _channelNameForSettings(soundEnabled: false, vibrateEnabled: false),
        description: desc,
        importance: Importance.defaultImportance,
        playSound: false,
        enableVibration: false,
      ),
    ];

    for (final channel in channels) {
      await androidPlugin.createNotificationChannel(channel);
    }
  }

  /// Initialize native system notification channel for Android/iOS and capture launch details.
  static Future<void> initialize([
    BuildContext? context,
    bool requestPermissionsOnInit = true,
  ]) async {
    if (!_isInitialized) {
      try {
        const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
        const darwinSettings = DarwinInitializationSettings(
          requestAlertPermission: true,
          requestBadgePermission: true,
          requestSoundPermission: true,
        );
        const initSettings = InitializationSettings(
          android: androidSettings,
          iOS: darwinSettings,
        );

        await _localNotificationsPlugin.initialize(
          initSettings,
          onDidReceiveNotificationResponse: (response) {
            handleNotificationTap(response.payload);
          },
        );

        final launchDetails = await _localNotificationsPlugin.getNotificationAppLaunchDetails();
        if (launchDetails != null &&
            launchDetails.didNotificationLaunchApp &&
            launchDetails.notificationResponse?.payload != null &&
            launchDetails.notificationResponse!.payload!.isNotEmpty) {
          _pendingNotificationPayload = launchDetails.notificationResponse!.payload;
        }

        await _ensureAndroidChannelsCreated(_localNotificationsPlugin);
        _isInitialized = true;
      } catch (e) {
        debugPrint('ChatNotificationService initialize skipped: $e');
        return;
      }
    }

    if (requestPermissionsOnInit) {
      await requestPermissions();
    }
  }

  /// Request OS notification permissions (Android 13+ POST_NOTIFICATIONS & iOS alerts/sound).
  static Future<void> requestPermissions() async {
    if (_hasRequestedPermissions) return;
    try {
      await initialize(null, false);
      if (!_isInitialized) return;
      _hasRequestedPermissions = true;

      final androidPlugin = _localNotificationsPlugin
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      if (androidPlugin != null) {
        await androidPlugin.requestNotificationsPermission();
      }

      final iosPlugin = _localNotificationsPlugin
          .resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
      if (iosPlugin != null) {
        await iosPlugin.requestPermissions(alert: true, badge: true, sound: true);
      }
    } catch (e) {
      debugPrint('ChatNotificationService permission request skipped: $e');
    }
  }

  /// Mark that HomeScreen/root navigation is ready and open any pending cold-start notification.
  static void markAppNavigationReady() {
    _isAppNavigationReady = true;
    consumePendingNotificationNavigation();
  }

  static void consumePendingNotificationNavigation() {
    final pending = _pendingNotificationPayload;
    if (pending == null || pending.isEmpty) return;
    if (!_isAppNavigationReady) return;
    if (openChatFromPayload(pending)) {
      _pendingNotificationPayload = null;
    }
  }

  static void handleNotificationTap(String? payload) {
    if (payload == null || payload.trim().isEmpty) return;

    if (!_isAppNavigationReady || navigatorKey.currentState == null) {
      _pendingNotificationPayload = payload;
      return;
    }

    if (!openChatFromPayload(payload)) {
      _pendingNotificationPayload = payload;
    } else {
      _pendingNotificationPayload = null;
    }
  }

  static bool openChatFromPayload(String? payload) {
    final target = parsePayload(payload);
    if (target == null) return false;

    final nav = navigatorKey.currentState;
    if (nav == null) return false;

    final bool alreadyViewingTarget =
        (activeConversationId != null && activeConversationId == target.conversationId) ||
        (activeTargetUserId != null && activeTargetUserId == target.otherUserId);
    if (alreadyViewingTarget) {
      return true;
    }

    final route = MaterialPageRoute<void>(
      builder: (_) => ChatDetailScreen(
        conversationId: target.conversationId,
        targetUserId: target.otherUserId,
        chatData: {
          'id': target.otherUserId.toString(),
          'name': target.otherUserName,
          'subtitle': AppLanguage.trCode('live_work_chat'),
          'avatar': target.otherUserAvatar ?? '',
          'isOnline': target.isOnline,
          if (target.lastSeen != null) 'last_seen': target.lastSeen,
          'is_blocked': target.isBlocked,
          'blocked_by_me': target.blockedByMe,
          if (target.blockedById != null) 'blocked_by_id': target.blockedById,
        },
      ),
    );

    if (activeConversationId != null || activeTargetUserId != null) {
      nav.pushReplacement(route);
    } else {
      nav.push(route);
    }
    return true;
  }

  /// Start periodic polling for new incoming chat messages.
  static void startListening([
    BuildContext? context,
    bool requestPermissionsOnStart = true,
  ]) {
    initialize(context, requestPermissionsOnStart);
    _notificationTimer?.cancel();

    // Check immediately and then every 5 seconds while the isolate is alive.
    checkForNewMessages();
    _notificationTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      checkForNewMessages();
    });
  }

  static void _loadPersistedFingerprintsIfNeeded() {
    if (_hasLoadedPersistedFingerprints) return;
    _lastKnownMessageFingerprints
      ..clear()
      ..addAll(StorageService.getNotifiedChatFingerprints());
    _hasLoadedPersistedFingerprints = true;
  }

  /// Check conversations once and notify for any new unread incoming messages.
  static Future<void> checkForNewMessages() async {
    if (_isChecking) return;
    if (!AuthService.isLoggedIn()) return;

    final lifecycleState = WidgetsBinding.instance.lifecycleState;
    if (lifecycleState == AppLifecycleState.detached) return;

    _isChecking = true;
    try {
      await StorageService.init();
      _loadPersistedFingerprintsIfNeeded();

      final conversations = await ChatService.fetchConversations();
      if (!ChatService.lastConversationsFetchSucceeded) return;

      final bool notificationsEnabled = StorageService.getNotifMessages();
      final bool soundEnabled = StorageService.getNotifSound();
      final bool vibrateEnabled = StorageService.getNotifVibrate();
      final bool isAppInForeground =
          lifecycleState == null || lifecycleState == AppLifecycleState.resumed;

      bool fingerprintsChanged = false;

      for (final convo in conversations) {
        if (convo.unreadCount <= 0 || convo.lastMessageBody == null) {
          if (_lastKnownMessageFingerprints.remove(convo.id) != null) {
            fingerprintsChanged = true;
          }
          continue;
        }

        if (convo.isLastMessageFromMe || convo.isBlocked) {
          continue;
        }

        final fingerprint = buildMessageFingerprint(convo);
        final bool isCurrentlyViewingThisChat =
            (activeConversationId != null && activeConversationId == convo.id) ||
            (activeTargetUserId != null && activeTargetUserId == convo.otherUserId);

        if (isAppInForeground && isCurrentlyViewingThisChat) {
          if (_lastKnownMessageFingerprints[convo.id] != fingerprint) {
            _lastKnownMessageFingerprints[convo.id] = fingerprint;
            fingerprintsChanged = true;
          }
          continue;
        }

        if (_lastKnownMessageFingerprints[convo.id] != fingerprint) {
          _lastKnownMessageFingerprints[convo.id] = fingerprint;
          fingerprintsChanged = true;

          if (notificationsEnabled) {
            await _dispatchNotification(
              conversation: convo,
              soundEnabled: soundEnabled,
              vibrateEnabled: vibrateEnabled,
              allowForegroundIosHaptic: isAppInForeground,
            );
          }
        }
      }

      if (fingerprintsChanged) {
        await StorageService.saveNotifiedChatFingerprints(_lastKnownMessageFingerprints);
      }
    } finally {
      _isChecking = false;
    }
  }

  /// Background WorkManager isolate helper: checks `/chat/conversations` and shows local notifications.
  static Future<void> checkAndNotifyFromBackground(SharedPreferences prefs) async {
    try {
      final token = prefs.getString('auth_token');
      if (token == null || token.isEmpty) return;

      final notifMessages = prefs.getBool('notif_messages') ?? true;
      if (!notifMessages) return;

      final soundEnabled = prefs.getBool('notif_sound') ?? true;
      final vibrateEnabled = prefs.getBool('notif_vibrate') ?? true;

      final response = await http
          .get(
            Uri.parse(ApiConfig.conversations),
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
              'Authorization': 'Bearer $token',
            },
          )
          .timeout(const Duration(seconds: 12));

      if (response.statusCode < 200 || response.statusCode >= 300) return;
      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) return;
      final rawList = decoded['data'];
      if (rawList is! List) return;

      final conversations = rawList
          .whereType<Map<String, dynamic>>()
          .map(ConversationModel.fromJson)
          .toList();

      final storedMap = <int, String>{};
      final rawFingerprints = prefs.getString('notified_chat_fingerprints');
      if (rawFingerprints != null && rawFingerprints.isNotEmpty) {
        try {
          final parsed = jsonDecode(rawFingerprints) as Map<String, dynamic>;
          parsed.forEach((key, val) {
            final id = int.tryParse(key);
            if (id != null && val != null) {
              storedMap[id] = val.toString();
            }
          });
        } catch (_) {}
      }

      final plugin = FlutterLocalNotificationsPlugin();
      const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
      const darwinSettings = DarwinInitializationSettings();
      await plugin.initialize(
        const InitializationSettings(android: androidSettings, iOS: darwinSettings),
      );
      await _ensureAndroidChannelsCreated(plugin);

      bool changed = false;
      for (final convo in conversations) {
        if (convo.unreadCount <= 0 || convo.lastMessageBody == null) {
          if (storedMap.remove(convo.id) != null) {
            changed = true;
          }
          continue;
        }
        if (convo.isLastMessageFromMe || convo.isBlocked) continue;

        final fingerprint = buildMessageFingerprint(convo);
        if (storedMap[convo.id] != fingerprint) {
          storedMap[convo.id] = fingerprint;
          changed = true;

          await plugin.show(
            convo.id,
            convo.otherUserName,
            convo.lastMessageBody ?? AppLanguage.trCode('new_message_received'),
            buildNotificationDetails(
              soundEnabled: soundEnabled,
              vibrateEnabled: vibrateEnabled,
            ),
            payload: encodePayload(convo),
          );
        }
      }

      if (changed) {
        final encoded = <String, String>{};
        storedMap.forEach((k, v) {
          encoded[k.toString()] = v;
        });
        await prefs.setString('notified_chat_fingerprints', jsonEncode(encoded));
      }
    } catch (e) {
      debugPrint('[BackgroundChatNotifications] Error: $e');
    }
  }

  /// Stop periodic listening
  static void stopListening() {
    _notificationTimer?.cancel();
    _notificationTimer = null;
  }

  /// Clear in-memory & test state on logout or test teardown.
  static void resetState({bool clearTestOverride = false}) {
    stopListening();
    _lastKnownMessageFingerprints.clear();
    _hasLoadedPersistedFingerprints = false;
    _hasRequestedPermissions = false;
    _isChecking = false;
    _pendingNotificationPayload = null;
    _isAppNavigationReady = false;
    activeConversationId = null;
    activeTargetUserId = null;
    if (clearTestOverride) {
      notificationDispatcherOverride = null;
    }
  }

  static Future<void> _dispatchNotification({
    required ConversationModel conversation,
    required bool soundEnabled,
    required bool vibrateEnabled,
    bool allowForegroundIosHaptic = false,
  }) async {
    if (notificationDispatcherOverride != null) {
      await notificationDispatcherOverride!(
        conversation,
        soundEnabled: soundEnabled,
        vibrateEnabled: vibrateEnabled,
      );
      return;
    }

    await _showSystemNotification(
      conversation: conversation,
      soundEnabled: soundEnabled,
      vibrateEnabled: vibrateEnabled,
      allowForegroundIosHaptic: allowForegroundIosHaptic,
    );
  }

  /// Display native System Notification in Android/iOS notification panel.
  static Future<void> _showSystemNotification({
    required ConversationModel conversation,
    required bool soundEnabled,
    required bool vibrateEnabled,
    bool allowForegroundIosHaptic = false,
  }) async {
    if (!StorageService.getNotifMessages()) return;

    await initialize(null, false);

    if (allowForegroundIosHaptic && !kIsWeb && Platform.isIOS && vibrateEnabled && !soundEnabled) {
      try {
        await HapticFeedback.vibrate();
      } catch (_) {}
    }

    await _localNotificationsPlugin.show(
      conversation.id,
      conversation.otherUserName,
      conversation.lastMessageBody ?? AppLanguage.trCode('new_message_received'),
      buildNotificationDetails(
        soundEnabled: soundEnabled,
        vibrateEnabled: vibrateEnabled,
      ),
      payload: encodePayload(conversation),
    );
  }
}
