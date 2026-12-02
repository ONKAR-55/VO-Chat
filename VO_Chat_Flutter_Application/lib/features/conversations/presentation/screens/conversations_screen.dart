import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../core/widgets/vo_loading_indicator.dart';
import '../../../../core/widgets/vo_scaffold.dart';
import '../providers/conversations_provider.dart';

class ConversationsScreen extends StatefulWidget {
  const ConversationsScreen({super.key});

  @override
  State<ConversationsScreen> createState() => _ConversationsScreenState();
}

class _ConversationsScreenState extends State<ConversationsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<ConversationsProvider>().loadConversations();
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final provider = context.watch<ConversationsProvider>();

    Widget content;
    if (provider.isLoading) {
      content = const VoLoadingIndicator(message: 'Loading conversations...');
    } else if (provider.error != null) {
      content = Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off, size: 48, color: AppColors.alertRed),
              const SizedBox(height: 12),
              Text('Failed to load chats', style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              Text(provider.error!, textAlign: TextAlign.center, style: theme.textTheme.bodyMedium),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () => provider.loadConversations(),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    } else if (provider.conversations.isEmpty) {
      content = Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.chat_bubble_outline_rounded,
                size: 64,
                color: AppColors.primary.withValues(alpha: 0.6),
              ),
              const SizedBox(height: 16),
              Text('No conversations yet', style: theme.textTheme.headlineMedium),
              const SizedBox(height: 8),
              Text(
                'Tap the button below to start a secure conversation.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: AppColors.lightTextSecondary,
                ),
              ),
            ],
          ),
        ),
      );
    } else {
      content = RefreshIndicator(
        onRefresh: () => provider.loadConversations(),
        child: ListView.separated(
          itemCount: provider.conversations.length,
          separatorBuilder: (context, index) => const Divider(height: 1),
          itemBuilder: (context, index) {
            final conv = provider.conversations[index];
            return ListTile(
              leading: CircleAvatar(
                backgroundColor: AppColors.primary,
                child: Text(
                  conv.partner.nameOrPhone[0].toUpperCase(),
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                ),
              ),
              title: Row(
                children: [
                  Expanded(
                    child: Text(
                      conv.partner.nameOrPhone,
                      style: theme.textTheme.titleMedium,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (conv.scvEnabled)
                    const Icon(Icons.shield, size: 16, color: AppColors.secureGreen),
                ],
              ),
              subtitle: Text(
                conv.lastMessage?.payload ?? 'Conversation started',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: AppColors.lightTextSecondary,
                ),
              ),
              trailing: conv.unreadCount > 0
                  ? Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: const BoxDecoration(
                        color: AppColors.primary,
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        '${conv.unreadCount}',
                        style: const TextStyle(color: Colors.white, fontSize: 11),
                      ),
                    )
                  : null,
              onTap: () {
                context.push('/chat/${conv.id}');
              },
            );
          },
        ),
      );
    }

    return VoScaffold(
      appBar: AppBar(
        title: const Text('VO Chat'),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => context.push(RouteNames.settings),
          ),
        ],
      ),
      body: content,
      floatingActionButton: FloatingActionButton(
        backgroundColor: AppColors.primary,
        onPressed: () => context.push(RouteNames.contacts),
        child: const Icon(Icons.message_outlined, color: Colors.white),
      ),
    );
  }
}
