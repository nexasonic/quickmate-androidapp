import 'package:flutter/material.dart';
import '../core/app_dialogs.dart';
import '../core/app_language.dart';
import '../core/app_theme.dart';
import '../login_screen.dart';
import '../models/chat_model.dart';
import '../services/auth_service.dart';
import '../services/chat_service.dart';

class BlockedUsersScreen extends StatefulWidget {
  const BlockedUsersScreen({super.key});

  @override
  State<BlockedUsersScreen> createState() => _BlockedUsersScreenState();
}

class _BlockedUsersScreenState extends State<BlockedUsersScreen> {
  bool _isLoading = true;
  bool _isLoggedIn = false;
  List<BlockedUserModel> _blockedUsers = [];
  final Set<int> _unblockingIds = {};

  @override
  void initState() {
    super.initState();
    _loadBlockedUsers();
  }

  Future<void> _loadBlockedUsers() async {
    _isLoggedIn = AuthService.isLoggedIn();
    if (!_isLoggedIn) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _blockedUsers = [];
      });
      return;
    }

    setState(() {
      _isLoading = true;
    });

    final users = await ChatService.fetchBlockedUsers();
    if (!mounted) return;
    setState(() {
      _blockedUsers = users;
      _isLoading = false;
    });
  }

  Future<void> _confirmAndUnblock(BlockedUserModel blockedUser) async {
    if (_unblockingIds.contains(blockedUser.conversationId)) return;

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
            dialogContext.trParams('unblock_user_confirm_title', {'name': blockedUser.name}),
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: AppTheme.textPrimary(dialogContext),
            ),
          ),
          content: Text(
            dialogContext.trParams('unblock_user_confirm_desc', {'name': blockedUser.name}),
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
                backgroundColor: AppTheme.primary(dialogContext),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                elevation: 0,
              ),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(
                dialogContext.tr('unblock'),
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    setState(() {
      _unblockingIds.add(blockedUser.conversationId);
    });

    final result = await ChatService.unblockConversation(blockedUser.conversationId);
    if (!mounted) return;

    setState(() {
      _unblockingIds.remove(blockedUser.conversationId);
      if (result.success) {
        _blockedUsers.removeWhere((u) => u.conversationId == blockedUser.conversationId);
      }
    });

    if (result.success) {
      AppDialogs.showToastModal(
        context,
        message: context.trParams('user_unblocked_success', {'name': blockedUser.name}),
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
          context.tr('blocked_users'),
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
      ),
      body: !_isLoggedIn
          ? _buildGuestView(primaryDark)
          : RefreshIndicator(
              onRefresh: _loadBlockedUsers,
              color: primaryDark,
              child: _isLoading
                  ? Center(child: CircularProgressIndicator(color: primaryDark))
                  : _blockedUsers.isEmpty
                      ? LayoutBuilder(
                          builder: (context, constraints) => SingleChildScrollView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            child: ConstrainedBox(
                              constraints: BoxConstraints(minHeight: constraints.maxHeight),
                              child: Center(
                                child: Padding(
                                  padding: const EdgeInsets.all(32),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(18),
                                        decoration: BoxDecoration(
                                          color: primaryDark.withValues(alpha: 0.1),
                                          shape: BoxShape.circle,
                                        ),
                                        child: Icon(Icons.block_rounded, size: 44, color: primaryDark),
                                      ),
                                      const SizedBox(height: 16),
                                      Text(
                                        context.tr('no_blocked_users'),
                                        style: TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.bold,
                                          color: AppTheme.textPrimary(context),
                                        ),
                                        textAlign: TextAlign.center,
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        context.tr('no_blocked_users_desc'),
                                        style: TextStyle(
                                          fontSize: 13,
                                          color: AppTheme.textSecondary(context),
                                        ),
                                        textAlign: TextAlign.center,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        )
                      : ListView.builder(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.all(16),
                          itemCount: _blockedUsers.length,
                          itemBuilder: (context, index) {
                            final item = _blockedUsers[index];
                            final isBusy = _unblockingIds.contains(item.conversationId);
                            final avatar = item.avatarUrl;

                            return Container(
                              margin: const EdgeInsets.only(bottom: 12),
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: AppTheme.surface(context),
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(color: AppTheme.border(context)),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(
                                      alpha: AppTheme.isDark(context) ? 0.2 : 0.03,
                                    ),
                                    blurRadius: 10,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: Row(
                                children: [
                                  CircleAvatar(
                                    radius: 22,
                                    backgroundColor: primaryDark,
                                    backgroundImage: avatar != null && avatar.isNotEmpty
                                        ? NetworkImage(avatar)
                                        : null,
                                    child: avatar == null || avatar.isEmpty
                                        ? Text(
                                            item.name.isNotEmpty ? item.name[0].toUpperCase() : '?',
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontWeight: FontWeight.bold,
                                              fontSize: 16,
                                            ),
                                          )
                                        : null,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          item.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.bold,
                                            color: AppTheme.textPrimary(context),
                                          ),
                                        ),
                                        if (item.headline != null && item.headline!.trim().isNotEmpty) ...[
                                          const SizedBox(height: 2),
                                          Text(
                                            item.headline!.trim(),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: AppTheme.textSecondary(context),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  OutlinedButton(
                                    onPressed: isBusy ? null : () => _confirmAndUnblock(item),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: primaryDark,
                                      side: BorderSide(color: primaryDark),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                    ),
                                    child: isBusy
                                        ? SizedBox(
                                            width: 16,
                                            height: 16,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: primaryDark,
                                            ),
                                          )
                                        : Text(
                                            context.tr('unblock'),
                                            style: const TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 13,
                                            ),
                                          ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
            ),
    );
  }

  Widget _buildGuestView(Color primaryDark) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.lock_outline_rounded, size: 52, color: primaryDark),
            const SizedBox(height: 16),
            Text(
              context.tr('sign_in_required'),
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.bold,
                color: AppTheme.textPrimary(context),
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              context.tr('sign_in_blocked_desc'),
              style: TextStyle(fontSize: 13, color: AppTheme.textSecondary(context)),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: () async {
                final loggedIn = await Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => const LoginScreen()),
                );
                if (loggedIn == true) {
                  _loadBlockedUsers();
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: primaryDark,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              ),
              child: Text(
                context.tr('sign_in_now'),
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
