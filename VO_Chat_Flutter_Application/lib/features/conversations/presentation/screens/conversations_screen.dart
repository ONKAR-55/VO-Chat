import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../core/di/service_locator.dart';
import '../../../../core/widgets/vo_loading_indicator.dart';
import '../../../../core/widgets/vo_scaffold.dart';
import '../../data/conversations_repository.dart';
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

  void _showNewChatDialog() {
    final searchController = TextEditingController();
    final repo = sl<ConversationsRepository>();
    bool isSearching = false;
    List<dynamic> searchResults = [];
    String? searchError;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (modalContext) {
        return StatefulBuilder(
          builder: (sheetContext, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(sheetContext).viewInsets.bottom,
                left: 16,
                right: 16,
                top: 20,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Start New Chat',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.pop(modalContext),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: searchController,
                    decoration: InputDecoration(
                      hintText: 'Search by phone number or username',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: IconButton(
                        icon: const Icon(Icons.arrow_forward),
                        onPressed: () async {
                          final q = searchController.text.trim();
                          if (q.isEmpty) return;

                          setModalState(() {
                            isSearching = true;
                            searchError = null;
                          });

                          try {
                            final results = await repo.searchUsers(q);
                            setModalState(() {
                              searchResults = results;
                              isSearching = false;
                            });
                          } catch (e) {
                            setModalState(() {
                              searchError = 'User search failed: $e';
                              isSearching = false;
                            });
                          }
                        },
                      ),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (isSearching)
                    const Padding(
                      padding: EdgeInsets.all(16.0),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                  if (searchError != null)
                    Padding(
                      padding: const EdgeInsets.all(8.0),
                      child: Text(searchError!, style: const TextStyle(color: AppColors.alertRed)),
                    ),
                  if (!isSearching && searchResults.isNotEmpty)
                    ListView.builder(
                      shrinkWrap: true,
                      itemCount: searchResults.length,
                      itemBuilder: (ctx, idx) {
                        final user = searchResults[idx];
                        return ListTile(
                          leading: CircleAvatar(
                            backgroundColor: AppColors.primary,
                            child: Text(
                              (user.nameOrPhone as String)[0].toUpperCase(),
                              style: const TextStyle(color: Colors.white),
                            ),
                          ),
                          title: Text(user.nameOrPhone),
                          subtitle: Text(user.phoneNumber),
                          onTap: () async {
                            Navigator.pop(modalContext);
                            final provider = context.read<ConversationsProvider>();
                            final conv = await provider.startConversation(user.id);
                            if (conv != null && mounted) {
                              context.push('/chat/${conv.id}');
                            }
                          },
                        );
                      },
                    ),
                  const SizedBox(height: 24),
                ],
              ),
            );
          },
        );
      },
    );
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
        onPressed: _showNewChatDialog,
        child: const Icon(Icons.message_outlined, color: Colors.white),
      ),
    );
  }
}
