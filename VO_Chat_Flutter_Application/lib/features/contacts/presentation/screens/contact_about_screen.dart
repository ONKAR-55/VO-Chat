import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../core/di/service_locator.dart';
import '../../../../core/widgets/vo_scaffold.dart';
import '../../../conversations/data/conversations_repository.dart';
import '../../../conversations/domain/models/conversation_model.dart';
import '../../../conversations/presentation/providers/conversations_provider.dart';
import '../../../identity/data/users_repository.dart';

class ContactAboutArgs {
  final Conversation conversation;
  final VoidCallback? onClearHistory;
  final ValueChanged<bool>? onScvChanged;

  const ContactAboutArgs({
    required this.conversation,
    this.onClearHistory,
    this.onScvChanged,
  });
}

class ContactAboutScreen extends StatefulWidget {
  final ContactAboutArgs args;

  const ContactAboutScreen({super.key, required this.args});

  @override
  State<ContactAboutScreen> createState() => _ContactAboutScreenState();
}

class _ContactAboutScreenState extends State<ContactAboutScreen> {
  late bool _scvEnabled;
  bool _isBlocked = false;
  bool _isLoadingBlock = true;

  @override
  void initState() {
    super.initState();
    _scvEnabled = widget.args.conversation.scvEnabled;
    _checkBlockedStatus();
  }

  Future<void> _checkBlockedStatus() async {
    try {
      final usersRepo = sl<UsersRepository>();
      final blockedList = await usersRepo.getBlockedUsers();
      final isBlocked = blockedList.any(
        (item) => item['id'] == widget.args.conversation.partner.id,
      );
      if (mounted) {
        setState(() {
          _isBlocked = isBlocked;
          _isLoadingBlock = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isLoadingBlock = false;
        });
      }
    }
  }

  Future<void> _toggleScv(bool val) async {
    setState(() {
      _scvEnabled = val;
    });

    try {
      final repo = sl<ConversationsRepository>();
      await repo.toggleScv(widget.args.conversation.id, val);
      widget.args.onScvChanged?.call(val);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              val
                  ? 'Secure Chat Visibility (SCV) enabled'
                  : 'SCV protection disabled',
            ),
            backgroundColor: val ? AppColors.secureGreen : AppColors.primary,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _scvEnabled = !val;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to update SCV: $e'),
            backgroundColor: AppColors.alertRed,
          ),
        );
      }
    }
  }

  Future<void> _confirmClearChat() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear Chat History?'),
        content: const Text(
          'This will permanently wipe all local encrypted message records for this conversation.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: AppColors.alertRed),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Clear'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      widget.args.onClearHistory?.call();
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Chat history cleared.')));
    }
  }

  Future<void> _toggleBlock() async {
    final partner = widget.args.conversation.partner;
    final actionName = _isBlocked ? 'Unblock' : 'Block';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('$actionName ${partner.nameOrPhone}?'),
        content: Text(
          _isBlocked
              ? 'This contact will be able to send you messages and start chats again.'
              : 'Blocked contacts will no longer be able to send you messages or reach your device.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: _isBlocked
                  ? AppColors.primary
                  : AppColors.alertRed,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(actionName),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      try {
        final usersRepo = sl<UsersRepository>();
        if (_isBlocked) {
          await usersRepo.unblockUser(partner.id);
        } else {
          await usersRepo.blockUser(partner.id);
        }
        setState(() {
          _isBlocked = !_isBlocked;
        });
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                '${partner.nameOrPhone} has been ${_isBlocked ? "blocked" : "unblocked"}.',
              ),
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Action failed: $e'),
              backgroundColor: AppColors.alertRed,
            ),
          );
        }
      }
    }
  }

  Future<void> _confirmDeleteChat() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Chat?'),
        content: const Text(
          'Delete this conversation from your chats list and purge all local encrypted messages?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: AppColors.alertRed),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      widget.args.onClearHistory?.call();
      final convProvider = context.read<ConversationsProvider>();
      convProvider.loadConversations();
      context.go(RouteNames.conversations);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final partner = widget.args.conversation.partner;

    return VoScaffold(
      appBar: AppBar(title: const Text('Contact Info')),
      body: ListView(
        children: [
          const SizedBox(height: 24),
          // Identity Header
          Center(
            child: CircleAvatar(
              radius: 48,
              backgroundColor: AppColors.primary,
              child: Text(
                partner.nameOrPhone[0].toUpperCase(),
                style: const TextStyle(
                  fontSize: 36,
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Center(
            child: Text(
              partner.nameOrPhone,
              style: theme.textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Center(
            child: InkWell(
              onTap: () {
                Clipboard.setData(ClipboardData(text: partner.phoneNumber));
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Phone number copied to clipboard'),
                  ),
                );
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      partner.phoneNumber,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: AppColors.lightTextSecondary,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(width: 6),
                    const Icon(
                      Icons.copy,
                      size: 14,
                      color: AppColors.lightTextSecondary,
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 24),
          const Divider(thickness: 8, color: Color(0x10000000)),

          // Privacy & Security Controls Section
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Text(
              'PRIVACY & SECURITY',
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.bold,
                letterSpacing: 1.1,
                color: AppColors.lightTextSecondary,
              ),
            ),
          ),
          ListTile(
            leading: const Icon(
              Icons.lock_outline,
              color: AppColors.secureGreen,
            ),
            title: const Text('End-to-End Encryption'),
            subtitle: const Text(
              'Messages are end-to-end encrypted with Signal Double Ratchet.',
            ),
            trailing: const Icon(
              Icons.verified,
              color: AppColors.secureGreen,
              size: 20,
            ),
          ),
          SwitchListTile(
            secondary: Icon(
              Icons.shield,
              color: _scvEnabled
                  ? AppColors.secureGreen
                  : AppColors.lightTextSecondary,
            ),
            title: const Text('Secure Chat Visibility (SCV)'),
            subtitle: const Text(
              'Require biometric or PIN authentication before revealing this chat.',
            ),
            value: _scvEnabled,
            activeThumbColor: AppColors.secureGreen,
            onChanged: _toggleScv,
          ),
          const Divider(thickness: 8, color: Color(0x10000000)),

          // Conversation & Moderation Actions Section
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Text(
              'CHAT ACTIONS',
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.bold,
                letterSpacing: 1.1,
                color: AppColors.lightTextSecondary,
              ),
            ),
          ),
          ListTile(
            leading: const Icon(
              Icons.cleaning_services_outlined,
              color: AppColors.alertRed,
            ),
            title: const Text(
              'Clear Chat History',
              style: TextStyle(
                color: AppColors.alertRed,
                fontWeight: FontWeight.w500,
              ),
            ),
            subtitle: const Text(
              'Purge all decrypted and stored messages for this chat',
            ),
            onTap: _confirmClearChat,
          ),
          ListTile(
            leading: Icon(
              _isBlocked ? Icons.check_circle_outline : Icons.block,
              color: AppColors.alertRed,
            ),
            title: Text(
              _isBlocked
                  ? 'Unblock ${partner.nameOrPhone}'
                  : 'Block ${partner.nameOrPhone}',
              style: const TextStyle(
                color: AppColors.alertRed,
                fontWeight: FontWeight.w500,
              ),
            ),
            subtitle: Text(
              _isBlocked
                  ? 'Allow incoming messages from this user'
                  : 'Block all incoming messages and calls from this user',
            ),
            trailing: _isLoadingBlock
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : null,
            onTap: _isLoadingBlock ? null : _toggleBlock,
          ),
          ListTile(
            leading: const Icon(
              Icons.delete_forever_outlined,
              color: AppColors.alertRed,
            ),
            title: const Text(
              'Delete Chat',
              style: TextStyle(
                color: AppColors.alertRed,
                fontWeight: FontWeight.w500,
              ),
            ),
            subtitle: const Text(
              'Remove from your chat list and delete all records',
            ),
            onTap: _confirmDeleteChat,
          ),
          const SizedBox(height: 40),
        ],
      ),
    );
  }
}
