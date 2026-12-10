import 'dart:async';
import 'package:flutter/material.dart';
import 'card_detail_screen.dart';
import 'core/api_config.dart';
import 'core/api_service.dart';
import 'core/app_dialogs.dart';
import 'core/app_language.dart';
import 'core/app_theme.dart';
import 'login_screen.dart';
import 'models/card_type.dart';
import 'models/chat_model.dart';
import 'models/live_work_card_model.dart';
import 'services/auth_service.dart';
import 'services/chat_notification_service.dart';
import 'services/chat_service.dart';
import 'widgets/user_avatar.dart';

class ChatDetailScreen extends StatefulWidget {
  final Map<String, dynamic> chatData;
  final int? conversationId;
  final int? targetUserId;
  final LiveWorkCardModel? card;

  const ChatDetailScreen({
    super.key,
    required this.chatData,
    this.conversationId,
    this.targetUserId,
    this.card,
  });

  @override
  State<ChatDetailScreen> createState() => _ChatDetailScreenState();
}

class _ChatDetailScreenState extends State<ChatDetailScreen> {
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  int? _conversationId;
  LiveWorkCardModel? _referencedCard;
  List<ChatMessageModel> _messages = [];
  bool _isLoading = true;
  bool _isSending = false;

  Timer? _pollingTimer;
  bool _isUserOnline = false;
  String? _lastSeenText;
  bool _isBlocked = false;
  bool _blockedByMe = false;
  int? _blockedById;
  bool _allowsMessages = true;
  bool _isActionInProgress = false;

  @override
  void initState() {
    super.initState();
    _conversationId = widget.conversationId;
    _referencedCard = widget.card;
    _isUserOnline = widget.chatData['isOnline'] == true || widget.chatData['is_online'] == true;
    _lastSeenText = widget.chatData['last_seen']?.toString() ?? widget.chatData['lastSeen']?.toString();
    _isBlocked = widget.chatData['is_blocked'] == true || widget.chatData['isBlocked'] == true;
    _blockedByMe = widget.chatData['blocked_by_me'] == true || widget.chatData['blockedByMe'] == true;
    final rawBlockedById = widget.chatData['blocked_by_id'] ?? widget.chatData['blockedById'];
    _blockedById = rawBlockedById is int ? rawBlockedById : int.tryParse(rawBlockedById?.toString() ?? '');

    // Register active conversation ID & target user ID to suppress notifications for current open chat
    ChatNotificationService.activeConversationId = widget.conversationId;
    ChatNotificationService.activeTargetUserId = widget.targetUserId;

    _initAndLoadMessages();

    // Start 3-second periodic polling timer for new incoming messages & read ticks
    _pollingTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      _pollNewMessages();
    });
  }

  @override
  void dispose() {
    if (ChatNotificationService.activeConversationId == _conversationId) {
      ChatNotificationService.activeConversationId = null;
    }
    if (ChatNotificationService.activeTargetUserId == widget.targetUserId) {
      ChatNotificationService.activeTargetUserId = null;
    }

    _pollingTimer?.cancel();
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _applyBlockStatus(ChatBlockStatus? status) {
    if (status == null) return;
    _isBlocked = status.isBlocked;
    _blockedByMe = status.blockedByMe;
    _blockedById = status.blockedById;
    _allowsMessages = status.allowsMessages;
  }

  bool _blockStatusDiffers(ChatBlockStatus? status) {
    if (status == null) return false;
    return status.isBlocked != _isBlocked ||
        status.blockedByMe != _blockedByMe ||
        status.blockedById != _blockedById ||
        status.allowsMessages != _allowsMessages;
  }

  Future<void> _pollNewMessages() async {
    if (_conversationId == null || !mounted) return;

    _fetchTargetUserStatus();

    final result = await ChatService.fetchMessagesWithStatus(_conversationId!);
    if (!mounted || !result.success) return;

    final newMessages = result.messages;
    final bool blockChanged = _blockStatusDiffers(result.blockStatus);
    final existingIds = _messages.map((m) => m.id).toSet();
    final bool hasNewIncomingMessage = newMessages.any((m) => !existingIds.contains(m.id));
    bool hasChanges = newMessages.length != _messages.length;
    if (!hasChanges) {
      for (int i = 0; i < newMessages.length; i++) {
        if (newMessages[i].id != _messages[i].id ||
            newMessages[i].readAt != _messages[i].readAt ||
            newMessages[i].formattedTime != _messages[i].formattedTime) {
          hasChanges = true;
          break;
        }
      }
    }

    if (hasChanges || blockChanged) {
      setState(() {
        _messages = newMessages;
        _applyBlockStatus(result.blockStatus);
      });
      if (hasNewIncomingMessage) {
        _scrollToBottom();
      }
    }
  }

  Future<void> _initAndLoadMessages() async {
    setState(() {
      _isLoading = true;
    });

    _fetchTargetUserStatus();

    ChatStartResult? startResult;
    final initialCardSlug = widget.card?.resolvedCardType.snakeSlug ?? 'live_work';

    // If conversationId is not passed, start or retrieve conversation using targetUserId
    if (_conversationId == null && widget.targetUserId != null) {
      startResult = await ChatService.startConversationWithStatus(
        widget.targetUserId!,
        cardType: initialCardSlug,
        cardId: widget.card?.id,
      );
      _conversationId = startResult.conversationId;
    } else if (_conversationId == null && widget.chatData['id'] != null) {
      final parsedId = int.tryParse(widget.chatData['id'].toString());
      if (parsedId != null) {
        startResult = await ChatService.startConversationWithStatus(
          parsedId,
          cardType: initialCardSlug,
          cardId: widget.card?.id,
        );
        _conversationId = startResult.conversationId;
      }
    }

    if (startResult != null) {
      if (startResult.conversationId != null) {
        _applyBlockStatus(startResult.blockStatus);
      } else if (!startResult.allowsMessages) {
        _allowsMessages = false;
      }
    }

    if (_conversationId != null) {
      ChatNotificationService.activeConversationId = _conversationId;
      final result = await ChatService.fetchMessagesWithStatus(_conversationId!);
      if (!mounted) return;
      setState(() {
        if (result.success) {
          _messages = result.messages;
          _applyBlockStatus(result.blockStatus);
        }
        _isLoading = false;
      });
      _scrollToBottom();
    } else {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
      });
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
        Future.delayed(const Duration(milliseconds: 150), () {
          if (_scrollController.hasClients) {
            _scrollController.animateTo(
              _scrollController.position.maxScrollExtent,
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOut,
            );
          }
        });
      }
    });
  }

  Future<void> _sendMessage() async {
    final text = _messageController.text.trim();
    if (text.isEmpty || _isSending || _isBlocked || !_allowsMessages) return;

    if (_conversationId == null && widget.targetUserId != null) {
      final startResult = await ChatService.startConversationWithStatus(widget.targetUserId!);
      _conversationId = startResult.conversationId;
      if (mounted) {
        if (_conversationId != null) {
          _applyBlockStatus(startResult.blockStatus);
        } else if (!startResult.allowsMessages) {
          setState(() => _allowsMessages = false);
          return;
        }
      }
    }

    if (!mounted) return;

    if (_isBlocked || !_allowsMessages) {
      setState(() {});
      return;
    }

    if (_conversationId == null) {
      AppDialogs.showToastModal(
        context,
        message: context.tr('unable_start_convo'),
        icon: Icons.error_outline_rounded,
        iconColor: Colors.redAccent,
        iconBgColor: const Color(0xFFFEE2E2),
      );
      return;
    }

    setState(() {
      _isSending = true;
    });

    _messageController.clear();

    final newMsg = await ChatService.sendMessage(_conversationId!, text);

    if (!mounted) return;

    setState(() {
      _isSending = false;
      if (newMsg != null && !_messages.any((m) => m.id == newMsg.id)) {
        _messages.add(newMsg);
      }
    });

    if (newMsg == null) {
      await _pollNewMessages();
      return;
    }

    _scrollToBottom();
  }

  Future<bool> _showActionConfirmDialog({
    required String title,
    required String message,
    required String confirmLabel,
    required Color confirmColor,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppTheme.surface(dialogContext),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(color: AppTheme.border(dialogContext)),
          ),
          title: Text(
            title,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: AppTheme.textPrimary(dialogContext),
            ),
          ),
          content: Text(
            message,
            style: TextStyle(color: AppTheme.textSecondary(dialogContext)),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(
                dialogContext.tr('cancel'),
                style: TextStyle(color: AppTheme.textSecondary(dialogContext)),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: confirmColor,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                elevation: 0,
              ),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(
                confirmLabel,
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        );
      },
    );
    return confirmed == true;
  }

  Future<void> _handleBlockUser() async {
    if (_conversationId == null || _isActionInProgress) return;
    final name = widget.chatData['name']?.toString() ?? context.tr('user_fallback');

    final confirmed = await _showActionConfirmDialog(
      title: context.trParams('block_user_confirm_title', {'name': name}),
      message: context.tr('block_user_confirm_desc'),
      confirmLabel: context.tr('block_user'),
      confirmColor: const Color(0xFFDC2626),
    );
    if (!confirmed || !mounted) return;

    setState(() => _isActionInProgress = true);
    final result = await ChatService.blockConversation(_conversationId!);
    if (!mounted) return;

    setState(() {
      _isActionInProgress = false;
      if (result.success) {
        _applyBlockStatus(
          result.blockStatus ?? const ChatBlockStatus(isBlocked: true, blockedByMe: true),
        );
      }
    });

    AppDialogs.showToastModal(
      context,
      message: result.success
          ? context.trParams('user_blocked_success', {'name': name})
          : result.message,
      icon: result.success ? Icons.block_rounded : Icons.error_outline_rounded,
      iconColor: result.success ? const Color(0xFFDC2626) : Colors.redAccent,
      iconBgColor: const Color(0xFFFEE2E2),
    );
  }

  Future<void> _handleUnblockUser() async {
    if (_conversationId == null || _isActionInProgress) return;
    final name = widget.chatData['name']?.toString() ?? context.tr('user_fallback');

    final confirmed = await _showActionConfirmDialog(
      title: context.trParams('unblock_user_confirm_title', {'name': name}),
      message: context.trParams('unblock_user_confirm_desc', {'name': name}),
      confirmLabel: context.tr('unblock_user'),
      confirmColor: AppTheme.primary(context),
    );
    if (!confirmed || !mounted) return;

    setState(() => _isActionInProgress = true);
    final result = await ChatService.unblockConversation(_conversationId!);
    if (!mounted) return;

    setState(() {
      _isActionInProgress = false;
      if (result.success) {
        _applyBlockStatus(
          result.blockStatus ?? const ChatBlockStatus(isBlocked: false, blockedByMe: false),
        );
      }
    });

    if (result.success) {
      AppDialogs.showToastModal(
        context,
        message: context.trParams('user_unblocked_success', {'name': name}),
      );
    } else {
      AppDialogs.showToastModal(
        context,
        message: result.message,
        icon: Icons.error_outline_rounded,
        iconColor: Colors.redAccent,
        iconBgColor: const Color(0xFFFEE2E2),
      );
    }
  }

  Future<void> _handleDeleteChat() async {
    if (_conversationId == null || _isActionInProgress) return;

    final confirmed = await _showActionConfirmDialog(
      title: context.tr('delete_chat_confirm_title'),
      message: context.tr('delete_chat_confirm_desc'),
      confirmLabel: context.tr('delete_chat'),
      confirmColor: const Color(0xFFDC2626),
    );
    if (!confirmed || !mounted) return;

    setState(() => _isActionInProgress = true);
    final deleted = await ChatService.deleteConversation(_conversationId!);
    if (!mounted) return;

    setState(() => _isActionInProgress = false);

    if (deleted) {
      Navigator.pop(context, true);
    } else {
      AppDialogs.showToastModal(
        context,
        message: context.tr('error'),
        icon: Icons.error_outline_rounded,
        iconColor: Colors.redAccent,
        iconBgColor: const Color(0xFFFEE2E2),
      );
    }
  }

  Future<void> _fetchTargetUserStatus() async {
    if (widget.targetUserId == null || _isBlocked) return;

    try {
      final response = await ApiService.get('${ApiConfig.baseUrl}/users/${widget.targetUserId}/profile');
      if (response.success && response.data != null && mounted) {
        final profile = response.data['profile'] as Map<String, dynamic>? ?? {};
        final isOnline = profile['is_online'] == true || response.data['is_online'] == true;
        final allowMsg = response.data['allow_messages'] != false && response.data['allow_messages'] != 0;
        final lastSeen = profile['last_seen_human']?.toString() ??
            profile['last_seen']?.toString() ??
            response.data['last_seen_human']?.toString();

        setState(() {
          _isUserOnline = isOnline;
          _allowsMessages = allowMsg;
          if (lastSeen != null && lastSeen.isNotEmpty) {
            _lastSeenText = lastSeen;
          }
        });
      }
    } catch (e) {
      debugPrint('Error fetching target user status: $e');
    }
  }

  String get _formattedSubtitle {
    if (_isUserOnline) return context.tr('online');
    if (_lastSeenText != null && _lastSeenText!.isNotEmpty) {
      final cleanText = _lastSeenText!
          .replaceAll('Last seen ', '')
          .replaceAll('last seen ', '')
          .replaceAll('seen ', '')
          .replaceAll('Last ', '')
          .trim();
      return '${context.tr('last_seen')} $cleanText';
    }
    return context.tr('offline');
  }

  Widget _buildGuestPromptScreen() {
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
        title: Text(context.tr('chat'), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: AppTheme.isDark(context) ? const Color(0xFF134E4A) : const Color(0xFFE6F4F1),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.lock_outline_rounded, size: 54, color: primaryDark),
              ),
              const SizedBox(height: 20),
              Text(
                context.tr('sign_in_required'),
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: AppTheme.textPrimary(context)),
              ),
              const SizedBox(height: 8),
              Text(
                context.tr('sign_in_dm_desc'),
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: AppTheme.textSecondary(context), height: 1.4),
              ),
              const SizedBox(height: 28),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton.icon(
                  onPressed: () async {
                    final result = await Navigator.push(
                      context,
                      MaterialPageRoute(builder: (context) => const LoginScreen()),
                    );
                    if (result == true) {
                      _initAndLoadMessages();
                    }
                  },
                  icon: const Icon(Icons.login_rounded, color: Colors.white),
                  label: Text(context.tr('sign_in_register'), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.white)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryDark,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!AuthService.isLoggedIn()) {
      return _buildGuestPromptScreen();
    }

    final primaryDark = AppTheme.primary(context);
    final avatar = widget.chatData['avatar']?.toString();
    final name = widget.chatData['name']?.toString() ?? context.tr('chat');

    return Scaffold(
      backgroundColor: AppTheme.background(context),
      appBar: AppBar(
        backgroundColor: AppTheme.background(context),
        elevation: 0,
        scrolledUnderElevation: 0,
        leadingWidth: 40,
        leading: IconButton(
          icon: Icon(
            Icons.chevron_left_rounded,
            color: AppTheme.textPrimary(context),
            size: 28,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: Row(
          children: [
            Stack(
              children: [
                UserAvatar(
                  imageUrl: avatar,
                  radius: 20,
                  backgroundColor: primaryDark,
                  fallbackIconSize: 20,
                ),
                if (_isUserOnline && !_isBlocked)
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: const Color(0xFF10B981),
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 1.5),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textPrimary(context),
                    ),
                  ),
                  Row(
                    children: [
                      if (_isBlocked) ...[
                        const Icon(Icons.block_rounded, color: Color(0xFFDC2626), size: 12),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            context.tr('blocked'),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFFDC2626),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ] else ...[
                        if (_isUserOnline) ...[
                          const Icon(Icons.brightness_1_rounded, color: Color(0xFF10B981), size: 8),
                          const SizedBox(width: 4),
                        ],
                        Flexible(
                          child: Text(
                            _formattedSubtitle,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: _isUserOnline ? FontWeight.bold : FontWeight.normal,
                              color: _isUserOnline ? const Color(0xFF10B981) : AppTheme.textSecondary(context),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          if (_isBlocked)
            Container(
              margin: const EdgeInsets.only(right: 4),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: AppTheme.isDark(context) ? const Color(0xFF450A0A) : const Color(0xFFFEE2E2),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFFCA5A5)),
              ),
              child: Text(
                context.tr('blocked'),
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFFDC2626),
                ),
              ),
            ),
          PopupMenuButton<String>(
            icon: Icon(
              Icons.more_vert_rounded,
              color: AppTheme.textPrimary(context),
            ),
            color: AppTheme.surface(context),
            enabled: !_isActionInProgress && _conversationId != null,
            onSelected: (value) {
              if (value == 'block') {
                _handleBlockUser();
              } else if (value == 'unblock') {
                _handleUnblockUser();
              } else if (value == 'delete') {
                _handleDeleteChat();
              }
            },
            itemBuilder: (menuContext) {
              final items = <PopupMenuEntry<String>>[];
              if (!_isBlocked) {
                items.add(
                  PopupMenuItem<String>(
                    value: 'block',
                    child: Row(
                      children: [
                        Icon(Icons.block_rounded, size: 18, color: AppTheme.textPrimary(menuContext)),
                        const SizedBox(width: 10),
                        Text(
                          menuContext.tr('block_user'),
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: AppTheme.textPrimary(menuContext),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              } else if (_blockedByMe) {
                items.add(
                  PopupMenuItem<String>(
                    value: 'unblock',
                    child: Row(
                      children: [
                        Icon(Icons.check_circle_outline_rounded, size: 18, color: primaryDark),
                        const SizedBox(width: 10),
                        Text(
                          menuContext.tr('unblock_user'),
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: primaryDark,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }
              items.add(
                PopupMenuItem<String>(
                  value: 'delete',
                  child: Row(
                    children: [
                      const Icon(Icons.delete_outline_rounded, size: 18, color: Color(0xFFDC2626)),
                      const SizedBox(width: 10),
                      Text(
                        menuContext.tr('delete_chat'),
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          color: Color(0xFFDC2626),
                        ),
                      ),
                    ],
                  ),
                ),
              );
              return items;
            },
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _initAndLoadMessages,
        color: primaryDark,
        child: Column(
          children: [
            // Message List
            Expanded(
              child: _isLoading
                  ? Center(
                      child: CircularProgressIndicator(color: primaryDark),
                    )
                  : _messages.isEmpty
                      ? SingleChildScrollView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          child: Container(
                            height: MediaQuery.of(context).size.height * 0.65,
                            alignment: Alignment.center,
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(Icons.chat_bubble_outline_rounded, size: 48, color: Colors.grey),
                                const SizedBox(height: 10),
                                Text(
                                  context.trParams('say_hello_to', {'name': name}),
                                  style: const TextStyle(color: Colors.grey, fontWeight: FontWeight.bold),
                                ),
                              ],
                            ),
                          ),
                        )
                      : ListView.builder(
                          controller: _scrollController,
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          itemCount: _messages.length,
                          itemBuilder: (context, index) {
                            final msg = _messages[index];
                            return _buildMessageBubble(msg);
                          },
                        ),
            ),

            // Message Input Field Bar
            _buildInputBar(),
          ],
        ),
      ),
    );
  }

  Widget _buildWorkCardBubble(Map<String, dynamic>? meta, {bool cardDeleted = false, bool cardExpired = false}) {
    final primaryDark = AppTheme.primary(context);
    final isDark = AppTheme.isDark(context);
    final title = meta?['title']?.toString() ?? context.tr('work_card');
    final subtitle = meta?['subtitle']?.toString() ?? '';
    final badge = meta?['badge']?.toString() ?? context.tr('live_work');
    final CardType metaType = CardType.tryParse(meta?['card_type']) ??
        CardType.tryParse(badge) ??
        _referencedCard?.resolvedCardType ??
        CardType.liveWork;
    final Color typeAccent = metaType.isLiveWork ? primaryDark : metaType.accentColor;
    final budget = meta?['budget']?.toString();
    final location = meta?['location']?.toString();
    final description = meta?['description']?.toString();
    final schedule = meta?['schedule']?.toString();
    final tags = meta?['tags'] is List ? (meta!['tags'] as List).map((e) => e.toString()).toList() : <String>[];
    final bool isDeleted = cardDeleted || (meta?['card_deleted'] == true);
    final bool isExpired = cardExpired || (meta?['card_expired'] == true);

    return Container(
      width: double.infinity,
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
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: isDark && metaType.isLiveWork
                      ? const Color(0xFF134E4A)
                      : metaType.lightBgColor,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  metaType.icon,
                  color: isDark && metaType.isLiveWork ? const Color(0xFF2DD4BF) : typeAccent,
                  size: 20,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        decoration: isDeleted ? TextDecoration.lineThrough : null,
                        color: isDeleted ? AppTheme.textSecondary(context) : AppTheme.textPrimary(context),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (subtitle.isNotEmpty)
                      Text(
                        subtitle,
                        style: TextStyle(fontSize: 11, color: AppTheme.textSecondary(context)),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: isDeleted ? AppTheme.textSecondary(context) : typeAccent,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  metaType.isLiveWork ? context.tr('live_work') : metaType.trLabel(context),
                  style: const TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Colors.white),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              if (location != null && location.isNotEmpty)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.location_on_outlined, size: 12, color: AppTheme.textSecondary(context)),
                    const SizedBox(width: 2),
                    Text(location, style: TextStyle(fontSize: 11, color: AppTheme.textSecondary(context))),
                  ],
                ),
              if (schedule != null && schedule.isNotEmpty)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.calendar_today_outlined, size: 12, color: AppTheme.textSecondary(context)),
                    const SizedBox(width: 2),
                    Text(schedule, style: TextStyle(fontSize: 11, color: AppTheme.textSecondary(context))),
                  ],
                ),
              if (budget != null && budget.isNotEmpty)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.payments_outlined,
                      size: 12,
                      color: isDark ? const Color(0xFF2DD4BF) : primaryDark,
                    ),
                    const SizedBox(width: 2),
                    Text(
                      budget.replaceAll('negotiable', context.tr('negotiable')),
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: isDark ? const Color(0xFF2DD4BF) : primaryDark,
                      ),
                    ),
                  ],
                ),
            ],
          ),
          if (description != null && description.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11, color: AppTheme.textSecondary(context), height: 1.3),
            ),
          ],
          if (tags.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: tags.map((t) {
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppTheme.subtleBackground(context),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: AppTheme.border(context)),
                  ),
                  child: Text(
                    t,
                    style: TextStyle(fontSize: 9, fontWeight: FontWeight.w600, color: AppTheme.textPrimary(context)),
                  ),
                );
              }).toList(),
            ),
          ],
          const SizedBox(height: 10),
          if (isDeleted)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF3F1D24) : const Color(0xFFFFF1F2),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: isDark ? const Color(0xFF881337) : const Color(0xFFFECDD3)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.delete_outline_rounded, size: 14, color: isDark ? const Color(0xFFFDA4AF) : const Color(0xFFBE123C)),
                  const SizedBox(width: 6),
                  Text(
                    context.tr('listing_deleted_unavailable'),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: isDark ? const Color(0xFFFDA4AF) : const Color(0xFFBE123C),
                    ),
                  ),
                ],
              ),
            )
          else if (isExpired)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: AppTheme.subtleBackground(context),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppTheme.border(context)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.schedule_rounded, size: 14, color: AppTheme.textSecondary(context)),
                  const SizedBox(width: 6),
                  Text(
                    context.tr('card_expired_badge'),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textSecondary(context),
                    ),
                  ),
                ],
              ),
            )
          else
            SizedBox(
              width: double.infinity,
              height: 34,
              child: OutlinedButton.icon(
                onPressed: () {
                  final rawMetaCardId = meta?['card_id'];
                  final int? metaCardId = rawMetaCardId is int
                      ? rawMetaCardId
                      : int.tryParse(rawMetaCardId?.toString() ?? '');
                  final resolvedSlug = metaType.apiSlug;
                  final LiveWorkCardModel? targetCard = (_referencedCard != null &&
                          (metaCardId == null || _referencedCard!.id == metaCardId))
                      ? _referencedCard
                      : (metaCardId != null
                          ? LiveWorkCardModel(
                              id: metaCardId,
                              title: title,
                              description: description,
                              location: location,
                              cardType: resolvedSlug,
                              cardTypeId: metaType.typeId,
                            )
                          : null);
                  if (targetCard != null) {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => CardDetailScreen(
                          card: targetCard,
                          cardType: resolvedSlug,
                        ),
                      ),
                    );
                  }
                },
                icon: Icon(
                  Icons.open_in_new_rounded,
                  size: 14,
                  color: isDark && metaType.isLiveWork ? const Color(0xFF2DD4BF) : typeAccent,
                ),
                label: Text(
                  metaType.isLiveWork
                      ? context.tr('view_live_work')
                      : context.trParams('view_type', {'type': metaType.trLabel(context)}),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: isDark && metaType.isLiveWork ? const Color(0xFF2DD4BF) : typeAccent,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  side: BorderSide(
                    color: isDark && metaType.isLiveWork ? const Color(0xFF2DD4BF) : typeAccent,
                    width: 1.2,
                  ),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildMessageBubble(ChatMessageModel msg) {
    final bool isMe = msg.isFromMe;
    final bool isDark = AppTheme.isDark(context);

    final Color sentBg = isDark ? const Color(0xFF065F46) : const Color(0xFFDCFCE7);
    final Color receivedBg = isDark ? const Color(0xFF1E293B) : Colors.white;

    final Color messageTextColor = isDark
        ? Colors.white
        : (isMe ? const Color(0xFF064E3B) : const Color(0xFF0F172A));

    final Color timestampColor = isDark
        ? const Color(0xFF94A3B8)
        : (isMe ? const Color(0xFF166534) : const Color(0xFF64748B));

    final bool isWorkCard = msg.type == 'work_card' || (msg.meta != null && msg.meta!['title'] != null);
    final String? messageTime = msg.formattedTime;

    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.82,
        ),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isMe ? sentBg : receivedBg,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(18),
            topRight: const Radius.circular(18),
            bottomLeft: Radius.circular(isMe ? 18 : 4),
            bottomRight: Radius.circular(isMe ? 4 : 18),
          ),
          border: Border.all(
            color: isDark
                ? (isMe ? const Color(0xFF047857) : AppTheme.border(context))
                : (isMe ? const Color(0xFFBBF7D0) : const Color(0xFFE2E8F0)),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.03),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (isWorkCard) ...[
              _buildWorkCardBubble(
                msg.meta,
                cardDeleted: msg.cardDeleted,
                cardExpired: msg.cardExpired,
              ),
              const SizedBox(height: 6),
            ],

            if (msg.attachmentUrl != null && msg.attachmentUrl!.isNotEmpty) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.network(
                  msg.attachmentUrl!,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) => const Icon(Icons.broken_image),
                ),
              ),
              const SizedBox(height: 6),
            ],

            if (msg.body.isNotEmpty && !isWorkCard)
              Text(
                msg.body,
                style: TextStyle(
                  fontSize: 14,
                  color: messageTextColor,
                  height: 1.35,
                ),
              ),
            const SizedBox(height: 4),

            Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                const Spacer(),
                if (messageTime != null && messageTime.isNotEmpty)
                  Text(
                    messageTime,
                    style: TextStyle(
                      fontSize: 10,
                      color: timestampColor,
                    ),
                  ),
                if (isMe) ...[
                  const SizedBox(width: 4),
                  Icon(
                    Icons.done_all_rounded,
                    size: 15,
                    color: msg.isRead
                        ? const Color(0xFF38BDF8)
                        : (isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B)),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInputBar() {
    final primaryDark = AppTheme.primary(context);
    final name = widget.chatData['name']?.toString() ?? context.tr('user_fallback');

    if (!_allowsMessages) {
      final isDark = AppTheme.isDark(context);
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF451A03) : const Color(0xFFFFFBEB),
          border: const Border(
            top: BorderSide(color: Color(0xFFFCD34D)),
          ),
        ),
        child: SafeArea(
          top: false,
          child: Row(
            children: [
              const Icon(Icons.comments_disabled_rounded, size: 18, color: Color(0xFFD97706)),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  context.trParams('user_messages_disabled', {'name': name}),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: isDark ? const Color(0xFFFDE68A) : const Color(0xFF92400E),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (_isBlocked) {
      final isDark = AppTheme.isDark(context);
      final bannerBg = _blockedByMe
          ? (isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC))
          : (isDark ? const Color(0xFF450A0A) : const Color(0xFFFEF2F2));
      final bannerTextColor = _blockedByMe
          ? AppTheme.textSecondary(context)
          : const Color(0xFFDC2626);

      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: bannerBg,
          border: Border(
            top: BorderSide(
              color: _blockedByMe ? AppTheme.border(context) : const Color(0xFFFCA5A5),
            ),
          ),
        ),
        child: SafeArea(
          top: false,
          child: Row(
            children: [
              Icon(
                Icons.block_rounded,
                size: 18,
                color: _blockedByMe ? AppTheme.textSecondary(context) : const Color(0xFFDC2626),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  _blockedByMe
                      ? context.trParams('you_blocked_user', {'name': name})
                      : context.tr('chat_blocked_cannot_message'),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: bannerTextColor,
                  ),
                ),
              ),
              if (_blockedByMe) ...[
                const SizedBox(width: 10),
                ElevatedButton(
                  onPressed: _isActionInProgress ? null : _handleUnblockUser,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryDark,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: Text(
                    context.tr('unblock'),
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: AppTheme.background(context),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: AppTheme.isDark(context) ? 0.3 : 0.02),
            blurRadius: 10,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: AppTheme.surface(context),
                  borderRadius: BorderRadius.circular(28),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: AppTheme.isDark(context) ? 0.2 : 0.04),
                      blurRadius: 12,
                      offset: const Offset(0, 2),
                    ),
                  ],
                  border: Border.all(color: AppTheme.border(context)),
                ),
                child: TextField(
                  controller: _messageController,
                  style: TextStyle(color: AppTheme.textPrimary(context)),
                  onSubmitted: (_) => _sendMessage(),
                  decoration: InputDecoration(
                    hintText: context.tr('type_message_here'),
                    hintStyle: TextStyle(
                      color: AppTheme.textSecondary(context),
                      fontSize: 14,
                    ),
                    border: InputBorder.none,
                    isDense: true,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            GestureDetector(
              onTap: _isSending ? null : _sendMessage,
              child: Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: primaryDark,
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: _isSending
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                        )
                      : const Icon(
                          Icons.send_rounded,
                          color: Colors.white,
                          size: 20,
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
