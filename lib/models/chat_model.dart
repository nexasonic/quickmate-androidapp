import '../core/api_config.dart';
import '../core/app_language.dart';

class ConversationModel {
  final int id;
  final int otherUserId;
  final String otherUserName;
  final String? otherUserAvatar;
  final bool isOnline;
  final String? lastSeen;
  final int? lastMessageId;
  final String? lastMessageBody;
  final bool isLastMessageFromMe;
  final String? lastMessageTime;
  final int unreadCount;
  final bool isBlocked;
  final int? blockedById;
  final bool blockedByMe;

  ConversationModel({
    required this.id,
    required this.otherUserId,
    required this.otherUserName,
    this.otherUserAvatar,
    this.isOnline = false,
    this.lastSeen,
    this.lastMessageId,
    this.lastMessageBody,
    this.isLastMessageFromMe = false,
    this.lastMessageTime,
    this.unreadCount = 0,
    this.isBlocked = false,
    this.blockedById,
    this.blockedByMe = false,
  });

  factory ConversationModel.fromJson(Map<String, dynamic> json) {
    final otherUser = json['other_user'] as Map<String, dynamic>? ?? {};
    final lastMsg = json['last_message'] as Map<String, dynamic>?;

    final rawAvatar = otherUser['avatar_url']?.toString();
    final rawBlockedById = json['blocked_by_id'];
    final parsedBlockedById = rawBlockedById is int
        ? rawBlockedById
        : int.tryParse(rawBlockedById?.toString() ?? '');
    final rawLastMsgId = lastMsg?['id'];
    final parsedLastMsgId = rawLastMsgId is int
        ? rawLastMsgId
        : int.tryParse(rawLastMsgId?.toString() ?? '');

    return ConversationModel(
      id: json['id'] is int ? json['id'] : int.parse(json['id'].toString()),
      otherUserId: otherUser['id'] is int ? otherUser['id'] : int.tryParse(otherUser['id']?.toString() ?? '0') ?? 0,
      otherUserName: otherUser['name'] ?? AppLanguage.trCode('user_fallback'),
      otherUserAvatar: rawAvatar != null ? ApiConfig.fixImageUrl(rawAvatar) : null,
      isOnline: otherUser['is_online'] == true || otherUser['is_online'] == 1,
      lastSeen: otherUser['last_seen'],
      lastMessageId: parsedLastMsgId,
      lastMessageBody: lastMsg?['body'],
      isLastMessageFromMe: lastMsg?['is_from_me'] == true,
      lastMessageTime: lastMsg?['created_at'],
      unreadCount: json['unread_count'] is int ? json['unread_count'] : int.tryParse(json['unread_count']?.toString() ?? '0') ?? 0,
      isBlocked: json['is_blocked'] == true || json['is_blocked'] == 1,
      blockedById: parsedBlockedById,
      blockedByMe: json['blocked_by_me'] == true || json['blocked_by_me'] == 1,
    );
  }
}

class BlockedUserModel {
  final int conversationId;
  final int userId;
  final String name;
  final String? avatarUrl;
  final String? headline;
  final String? blockedAt;

  BlockedUserModel({
    required this.conversationId,
    required this.userId,
    required this.name,
    this.avatarUrl,
    this.headline,
    this.blockedAt,
  });

  factory BlockedUserModel.fromJson(Map<String, dynamic> json) {
    final userMap = json['user'] as Map<String, dynamic>? ?? {};
    final rawAvatar = userMap['avatar_url']?.toString();
    final convoIdRaw = json['conversation_id'];
    final userIdRaw = userMap['id'];

    return BlockedUserModel(
      conversationId: convoIdRaw is int ? convoIdRaw : int.tryParse(convoIdRaw?.toString() ?? '0') ?? 0,
      userId: userIdRaw is int ? userIdRaw : int.tryParse(userIdRaw?.toString() ?? '0') ?? 0,
      name: userMap['name']?.toString().trim().isNotEmpty == true
          ? userMap['name'].toString()
          : AppLanguage.trCode('user_fallback'),
      avatarUrl: rawAvatar != null && rawAvatar.isNotEmpty ? ApiConfig.fixImageUrl(rawAvatar) : null,
      headline: userMap['headline']?.toString(),
      blockedAt: json['blocked_at']?.toString(),
    );
  }
}

class ChatMessageModel {
  final int id;
  final int conversationId;
  final int senderId;
  final bool isFromMe;
  final String body;
  final String type;
  final String? attachmentUrl;
  final Map<String, dynamic>? meta;
  final bool cardDeleted;
  final bool cardExpired;
  final String? readAt;
  final String? createdAt;
  final String? createdAtHuman;

  ChatMessageModel({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.isFromMe,
    required this.body,
    this.type = 'text',
    this.attachmentUrl,
    this.meta,
    this.cardDeleted = false,
    this.cardExpired = false,
    this.readAt,
    this.createdAt,
    this.createdAtHuman,
  });

  bool get isRead => readAt != null && readAt!.isNotEmpty;

  /// Returns only the message clock time with AM/PM (e.g. `8:34 PM`).
  String? get formattedTime => formatCreatedAtHuman(createdAtHuman, createdAt);

  static final RegExp _amPmTimePattern = RegExp(
    r'^(1[0-2]|0?[1-9]):([0-5]\d)\s*([AP]M)$',
    caseSensitive: false,
  );

  static DateTime? _parseTimestamp(String? raw) {
    final trimmed = raw?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    return DateTime.tryParse(trimmed);
  }

  static String _formatTimeAmPm(DateTime dateTime) {
    final localDt = dateTime.toLocal();
    final hour24 = localDt.hour;
    final period = hour24 >= 12 ? 'PM' : 'AM';
    final hour12 = hour24 % 12 == 0 ? 12 : hour24 % 12;
    final minute = localDt.minute.toString().padLeft(2, '0');
    return '$hour12:$minute $period';
  }

  /// Formats a message timestamp as local 12-hour time with AM/PM (e.g. `8:34 PM`).
  static String? formatCreatedAtHuman(String? rawHuman, String? rawCreatedAt) {
    final parsed = _parseTimestamp(rawCreatedAt) ?? _parseTimestamp(rawHuman);
    if (parsed != null) {
      return _formatTimeAmPm(parsed);
    }

    final human = rawHuman?.trim();
    if (human != null && human.isNotEmpty) {
      final match = _amPmTimePattern.firstMatch(human);
      if (match != null) {
        final hour = int.parse(match.group(1)!);
        final minute = match.group(2)!;
        final period = match.group(3)!.toUpperCase();
        return '$hour:$minute $period';
      }
    }

    return null;
  }

  factory ChatMessageModel.fromJson(Map<String, dynamic> json) {
    final rawAttachment = json['attachment_url']?.toString();
    final rawMeta = json['meta'] is Map<String, dynamic> ? json['meta'] as Map<String, dynamic> : null;
    final rawCreatedAt = json['created_at']?.toString();
    final rawCreatedAtHuman = json['created_at_human']?.toString();

    return ChatMessageModel(
      id: json['id'] is int ? json['id'] : int.parse(json['id'].toString()),
      conversationId: json['conversation_id'] is int ? json['conversation_id'] : int.tryParse(json['conversation_id']?.toString() ?? '0') ?? 0,
      senderId: json['sender_id'] is int ? json['sender_id'] : int.tryParse(json['sender_id']?.toString() ?? '0') ?? 0,
      isFromMe: json['is_from_me'] == true,
      body: json['body'] ?? '',
      type: json['type'] ?? 'text',
      attachmentUrl: rawAttachment != null ? ApiConfig.fixImageUrl(rawAttachment) : null,
      meta: rawMeta,
      cardDeleted: json['card_deleted'] == true || rawMeta?['card_deleted'] == true,
      cardExpired: json['card_expired'] == true || rawMeta?['card_expired'] == true,
      readAt: json['read_at']?.toString(),
      createdAt: rawCreatedAt,
      createdAtHuman: formatCreatedAtHuman(rawCreatedAtHuman, rawCreatedAt),
    );
  }
}
