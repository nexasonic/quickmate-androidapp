import 'package:flutter/foundation.dart';
import '../core/api_config.dart';
import '../core/api_service.dart';
import '../core/storage_service.dart';
import '../models/chat_model.dart';

class ChatBlockStatus {
  final bool isBlocked;
  final int? blockedById;
  final bool blockedByMe;
  final bool allowsMessages;

  const ChatBlockStatus({
    this.isBlocked = false,
    this.blockedById,
    this.blockedByMe = false,
    this.allowsMessages = true,
  });

  factory ChatBlockStatus.fromMap(Map<String, dynamic>? map) {
    if (map == null) return const ChatBlockStatus();
    final rawBlockedById = map['blocked_by_id'];
    final parsedBlockedById = rawBlockedById is int
        ? rawBlockedById
        : int.tryParse(rawBlockedById?.toString() ?? '');
    final rawAllows = map['allows_messages'];
    final parsedAllows = rawAllows == null ? true : (rawAllows != false && rawAllows != 0);
    return ChatBlockStatus(
      isBlocked: map['is_blocked'] == true || map['is_blocked'] == 1,
      blockedById: parsedBlockedById,
      blockedByMe: map['blocked_by_me'] == true || map['blocked_by_me'] == 1,
      allowsMessages: parsedAllows,
    );
  }
}

class ChatStartResult {
  final int? conversationId;
  final ChatBlockStatus blockStatus;
  final bool allowsMessages;
  final String errorMessage;

  const ChatStartResult({
    this.conversationId,
    this.blockStatus = const ChatBlockStatus(),
    this.allowsMessages = true,
    this.errorMessage = '',
  });
}

class ChatMessagesResult {
  final bool success;
  final List<ChatMessageModel> messages;
  final ChatBlockStatus? blockStatus;

  const ChatMessagesResult({
    required this.success,
    required this.messages,
    this.blockStatus,
  });
}

class ChatActionResult {
  final bool success;
  final String message;
  final ChatBlockStatus? blockStatus;

  const ChatActionResult({
    required this.success,
    required this.message,
    this.blockStatus,
  });
}

class ChatService {
  static final ValueNotifier<int> unreadCountNotifier = ValueNotifier<int>(0);
  static bool lastConversationsFetchSucceeded = false;

  static void resetUnreadCount() {
    unreadCountNotifier.value = 0;
  }

  static int _parseNonNegativeInt(dynamic value) {
    if (value is int) return value > 0 ? value : 0;
    final parsed = int.tryParse(value?.toString() ?? '0') ?? 0;
    return parsed > 0 ? parsed : 0;
  }

  /// Fetch all active conversations for the authenticated user.
  static Future<List<ConversationModel>> fetchConversations() async {
    if (!StorageService.hasToken()) {
      lastConversationsFetchSucceeded = false;
      resetUnreadCount();
      return [];
    }

    final response = await ApiService.get(ApiConfig.conversations);

    if (response.success && response.data != null) {
      lastConversationsFetchSucceeded = true;
      final List list = response.data is List ? response.data : [];
      final conversations = list
          .map((item) => ConversationModel.fromJson(item as Map<String, dynamic>))
          .toList();
      final totalUnread = conversations.fold<int>(
        0,
        (sum, convo) => sum + (convo.unreadCount > 0 ? convo.unreadCount : 0),
      );
      unreadCountNotifier.value = totalUnread;
      return conversations;
    }
    lastConversationsFetchSucceeded = false;
    return [];
  }

  /// Start or retrieve an existing conversation with block metadata included.
  static Future<ChatStartResult> startConversationWithStatus(
    int targetUserId, {
    String? cardType,
    int? cardId,
  }) async {
    final Map<String, dynamic> body = {
      'user_id': targetUserId,
    };
    if (cardType != null) body['card_type'] = cardType;
    if (cardId != null) body['card_id'] = cardId;

    final response = await ApiService.post(
      ApiConfig.conversations,
      body: body,
    );

    if (response.success && response.data is Map<String, dynamic>) {
      final map = response.data as Map<String, dynamic>;
      final convoIdRaw = map['conversation_id'];
      final convoId = convoIdRaw is int ? convoIdRaw : int.tryParse(convoIdRaw?.toString() ?? '');
      final status = ChatBlockStatus.fromMap(map);
      return ChatStartResult(
        conversationId: convoId,
        blockStatus: status,
        allowsMessages: status.allowsMessages,
      );
    }
    final bool blockedByPrivacy = response.statusCode == 403 && response.message.toLowerCase().contains('messages');
    return ChatStartResult(
      allowsMessages: !blockedByPrivacy,
      errorMessage: response.message,
    );
  }

  /// Start or retrieve an existing conversation with a target user ID and optional referenced card.
  static Future<int?> startConversation(int targetUserId, {String? cardType, int? cardId}) async {
    final result = await startConversationWithStatus(
      targetUserId,
      cardType: cardType,
      cardId: cardId,
    );
    return result.conversationId;
  }

  /// Fetch messages along with latest conversation block metadata.
  static Future<ChatMessagesResult> fetchMessagesWithStatus(int conversationId) async {
    final response = await ApiService.get(ApiConfig.conversationMessages(conversationId));

    if (response.success && response.data != null) {
      final List list = response.data is List ? response.data : (response.data['data'] ?? []);
      final messages = list.map((item) => ChatMessageModel.fromJson(item as Map<String, dynamic>)).toList();
      final metaMap = response.meta;
      final blockStatus = (metaMap != null && (metaMap.containsKey('is_blocked') || metaMap.containsKey('allows_messages')))
          ? ChatBlockStatus.fromMap(metaMap)
          : null;
      return ChatMessagesResult(
        success: true,
        // Reverse if API returns newest first so newest is at the bottom
        messages: messages.reversed.toList(),
        blockStatus: blockStatus,
      );
    }
    return const ChatMessagesResult(success: false, messages: []);
  }

  /// Fetch messages for a specific conversation ID.
  static Future<List<ChatMessageModel>> fetchMessages(int conversationId) async {
    final result = await fetchMessagesWithStatus(conversationId);
    return result.messages;
  }

  /// Send a message in a conversation.
  static Future<ChatMessageModel?> sendMessage(int conversationId, String text) async {
    final response = await ApiService.post(
      ApiConfig.sendMessage(conversationId),
      body: {
        'body': text,
      },
    );

    if (response.success && response.data != null) {
      return ChatMessageModel.fromJson(response.data as Map<String, dynamic>);
    }
    return null;
  }

  static Future<ChatActionResult> _postBlockState(String url) async {
    final response = await ApiService.post(url);
    final dataMap = response.data is Map<String, dynamic> ? response.data as Map<String, dynamic> : null;
    return ChatActionResult(
      success: response.success,
      message: response.message,
      blockStatus: dataMap != null ? ChatBlockStatus.fromMap(dataMap) : null,
    );
  }

  /// Block the other participant in a conversation.
  static Future<ChatActionResult> blockConversation(int conversationId) {
    return _postBlockState(ApiConfig.blockChat(conversationId));
  }

  /// Unblock a conversation previously blocked by the current user.
  static Future<ChatActionResult> unblockConversation(int conversationId) {
    return _postBlockState(ApiConfig.unblockChat(conversationId));
  }

  /// Delete a conversation only for the authenticated user.
  static Future<bool> deleteConversation(int conversationId) async {
    final response = await ApiService.delete(ApiConfig.deleteChat(conversationId));
    if (response.success) {
      await fetchUnreadCount();
      return true;
    }
    return false;
  }

  /// Fetch all users currently blocked by the authenticated user.
  static Future<List<BlockedUserModel>> fetchBlockedUsers() async {
    if (!StorageService.hasToken()) {
      return [];
    }

    final response = await ApiService.get(ApiConfig.blockedUsers);
    if (response.success && response.data is List) {
      return (response.data as List)
          .whereType<Map<String, dynamic>>()
          .map(BlockedUserModel.fromJson)
          .toList();
    }
    return [];
  }

  /// Get total count of unread messages and update [unreadCountNotifier].
  static Future<int> fetchUnreadCount() async {
    if (!StorageService.hasToken()) {
      resetUnreadCount();
      return 0;
    }

    final response = await ApiService.get(ApiConfig.unreadChatCount);
    if (response.success && response.data != null) {
      final data = response.data;
      final rawCount = data is Map
          ? (data['unread_count'] ?? data['count'])
          : data;
      final count = _parseNonNegativeInt(rawCount);
      unreadCountNotifier.value = count;
      return count;
    }

    if (response.statusCode == 404) {
      await fetchConversations();
      return unreadCountNotifier.value;
    }

    if (!StorageService.hasToken()) {
      resetUnreadCount();
    }
    return unreadCountNotifier.value;
  }
}
