import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../core/di/service_locator.dart';
import '../../../../core/widgets/vo_loading_indicator.dart';
import '../../../../core/widgets/vo_scaffold.dart';
import '../../../authentication/presentation/providers/auth_provider.dart';
import '../../../contacts/presentation/screens/contact_about_screen.dart';
import '../../../conversations/data/conversations_repository.dart';
import '../../../conversations/domain/models/conversation_model.dart';
import '../../../../core/crypto/e2ee_engine.dart';
import '../../../../core/security/biometric_auth_service.dart';
import '../../data/key_bundles_remote_data_source.dart';
import '../../data/messaging_repository.dart';
import '../../data/socket_service.dart';
import '../../domain/models/chat_message.dart';
import '../../../scv/data/scv_settings_service.dart';
import '../../../scv/presentation/controllers/scv_controller.dart';
import '../../../scv/presentation/widgets/scv_concealed_view.dart';
import '../providers/chat_provider.dart';

class ChatScreen extends StatefulWidget {
  final String conversationId;

  const ChatScreen({super.key, required this.conversationId});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> with WidgetsBindingObserver {
  final _textController = TextEditingController();
  final _scrollController = ScrollController();
  late final ChatProvider _chatProvider;
  late final ScvController _scvController;
  Conversation? _conversation;
  bool _isLoadingConv = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _chatProvider = ChatProvider(
      repository: sl<MessagingRepository>(),
      socketService: sl<SocketService>(),
      e2eeEngine: sl.isRegistered<E2eeEngine>() ? sl<E2eeEngine>() : null,
      keyBundlesSource: sl.isRegistered<KeyBundlesRemoteDataSource>() ? sl<KeyBundlesRemoteDataSource>() : null,
    );

    _scvController = ScvController(
      biometricService: sl.isRegistered<BiometricAuthService>()
          ? sl<BiometricAuthService>()
          : LocalBiometricAuthService(),
    );
    _scvController.addListener(_onScvStateChanged);

    _loadConversationInfo();
  }

  void _onScvStateChanged() {
    if (_scvController.isScvEnabled && _scvController.isConcealed && !_chatProvider.isConcealed) {
      _chatProvider.concealMessages();
    }
  }

  Future<void> _loadConversationInfo() async {
    final repo = sl<ConversationsRepository>();
    final currentUserId = context.read<AuthProvider>().currentUser?.id ?? '';

    if (sl.isRegistered<ScvSettingsService>()) {
      final timeout = await sl<ScvSettingsService>().getSessionTimeout();
      _scvController.updateSessionTimeout(timeout);
    }

    try {
      final conv = await repo.getConversation(widget.conversationId);
      if (mounted) {
        setState(() {
          _conversation = conv;
          _isLoadingConv = false;
        });
        _scvController.initialize(conv.scvEnabled);
        _chatProvider.initChat(
          widget.conversationId,
          currentUserId,
          partnerUserId: conv.partner.id,
          isConcealed: conv.scvEnabled,
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isLoadingConv = false;
        });
        _chatProvider.initChat(widget.conversationId, currentUserId);
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _textController.dispose();
    _scrollController.dispose();
    _chatProvider.concealMessages();
    _chatProvider.dispose();
    _scvController.removeListener(_onScvStateChanged);
    _scvController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      if (!_chatProvider.isConcealed) {
        _chatProvider.syncOfflineMessages();
      }
    }
  }

  Future<void> _handleScvUnlock() async {
    final unlocked = await _scvController.requestReveal();
    if (unlocked && mounted) {
      await _chatProvider.revealAndDecryptMessages();
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _sendMessage() async {
    final text = _textController.text.trim();
    if (text.isEmpty) return;

    _textController.clear();
    await _chatProvider.sendMessage(text);
    _scrollToBottom();
  }

  void _openContactAbout() {
    if (_conversation == null) return;
    context.push(
      RouteNames.contactAbout,
      extra: ContactAboutArgs(
        conversation: _conversation!,
        onClearHistory: () {
          _chatProvider.clearHistory();
        },
        onScvChanged: (newVal) {
          setState(() {
            _conversation = _conversation!.copyWith(scvEnabled: newVal);
          });
          _scvController.updateScvPreference(newVal);
          if (newVal) {
            _chatProvider.concealMessages();
          } else {
            _chatProvider.revealAndDecryptMessages();
          }
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final partnerTitle = _conversation?.partner.nameOrPhone ?? 'Conversation';

    return ChangeNotifierProvider.value(
      value: _chatProvider,
      child: VoScaffold(
        appBar: AppBar(
          title: InkWell(
            onTap: _conversation != null ? _openContactAbout : null,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(partnerTitle, style: const TextStyle(fontSize: 16)),
                if (_conversation != null)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SizedBox(width: 6),
                      const Icon(Icons.lock_outline, size: 12, color: AppColors.lightTextSecondary),
                      const SizedBox(width: 2),
                      const Text(
                        'E2EE',
                        style: TextStyle(fontSize: 11, color: AppColors.lightTextSecondary, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
              ],
            ),
          ),
          actions: [
            if (_conversation != null && _conversation!.scvEnabled)
              IconButton(
                icon: Icon(
                  _scvController.isRevealed ? Icons.lock_open_rounded : Icons.lock_rounded,
                  color: AppColors.secureGreen,
                ),
                tooltip: _scvController.isRevealed ? 'Conceal chat now' : 'Chat is concealed',
                onPressed: () {
                  if (_scvController.isRevealed) {
                    _scvController.conceal();
                    _chatProvider.concealMessages();
                  } else {
                    _handleScvUnlock();
                  }
                },
              ),
            if (_conversation != null)
              IconButton(
                icon: Icon(
                  _conversation!.scvEnabled ? Icons.shield : Icons.shield_outlined,
                  color: _conversation!.scvEnabled ? AppColors.secureGreen : AppColors.lightTextSecondary,
                ),
                tooltip: _conversation!.scvEnabled ? 'Disable SCV Protection' : 'Enable SCV Protection',
                onPressed: () async {
                  final repo = sl<ConversationsRepository>();
                  final newVal = !_conversation!.scvEnabled;
                  await repo.toggleScv(_conversation!.id, newVal);
                  if (mounted) {
                    setState(() {
                      _conversation = _conversation!.copyWith(scvEnabled: newVal);
                    });
                    _scvController.updateScvPreference(newVal);
                    if (newVal) {
                      _chatProvider.concealMessages();
                    } else {
                      _chatProvider.revealAndDecryptMessages();
                    }
                  }
                },
              ),
          ],
        ),
        body: _isLoadingConv
            ? const VoLoadingIndicator(message: 'Opening conversation...')
            : AnimatedBuilder(
                animation: _scvController,
                builder: (context, _) {
                  if (_scvController.isConcealed) {
                    return ScvConcealedView(
                      onUnlockRequested: _handleScvUnlock,
                      isAuthenticating: _scvController.state == ScvState.authenticating,
                      errorMessage: _scvController.errorMessage,
                    );
                  }

                  return Consumer<ChatProvider>(
                    builder: (context, provider, _) {
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (provider.messages.isNotEmpty) {
                          _scrollToBottom();
                        }
                      });

                      return Column(
                        children: [
                          // Message history list
                          Expanded(
                            child: provider.isLoading
                                ? const VoLoadingIndicator()
                                : provider.messages.isEmpty
                                    ? const Center(
                                        child: Text(
                                          'No messages yet. Say hello!',
                                          style: TextStyle(color: AppColors.lightTextSecondary),
                                        ),
                                      )
                                    : ListView.builder(
                                        controller: _scrollController,
                                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
                                        itemCount: provider.messages.length,
                                        itemBuilder: (context, index) {
                                          final msg = provider.messages[index];
                                          return _buildMessageBubble(msg);
                                        },
                                      ),
                          ),

                          // Text input bar
                          _buildInputBar(),
                        ],
                      );
                    },
                  );
                },
              ),
      ),
    );
  }

  Widget _buildMessageBubble(ChatMessage msg) {
    final isMe = msg.isMe;

    Widget statusIcon = const SizedBox.shrink();
    if (isMe) {
      statusIcon = switch (msg.deliveryStatus) {
        MessageDeliveryStatus.sending => const SizedBox(
            width: 12,
            height: 12,
            child: CircularProgressIndicator(strokeWidth: 1.5, color: Colors.white70),
          ),
        MessageDeliveryStatus.sent => const Icon(Icons.check, size: 14, color: Colors.white70),
        MessageDeliveryStatus.delivered => const Icon(Icons.done_all, size: 14, color: Colors.white70),
        MessageDeliveryStatus.read => const Icon(Icons.done_all, size: 14, color: AppColors.secureGreen),
        MessageDeliveryStatus.failed => const Icon(Icons.error_outline, size: 14, color: AppColors.alertRed),
      };
    }

    final timeStr =
        '${msg.clientTimestamp.hour.toString().padLeft(2, '0')}:${msg.clientTimestamp.minute.toString().padLeft(2, '0')}';

    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.75,
        ),
        decoration: BoxDecoration(
          color: isMe ? AppColors.primary : Theme.of(context).cardColor,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(14),
            topRight: const Radius.circular(14),
            bottomLeft: Radius.circular(isMe ? 14 : 2),
            bottomRight: Radius.circular(isMe ? 2 : 14),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            Text(
              msg.payload,
              style: TextStyle(
                color: isMe ? Colors.white : Theme.of(context).textTheme.bodyLarge?.color,
                fontSize: 15,
              ),
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  timeStr,
                  style: TextStyle(
                    fontSize: 10,
                    color: isMe ? Colors.white70 : AppColors.lightTextSecondary,
                  ),
                ),
                if (isMe) ...[
                  const SizedBox(width: 4),
                  statusIcon,
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInputBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        border: Border(
          top: BorderSide(color: Theme.of(context).dividerColor.withValues(alpha: 0.2)),
        ),
      ),
      child: SafeArea(
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: _textController,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  hintText: 'Type a message...',
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                ),
                onSubmitted: (_) => _sendMessage(),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.send_rounded, color: AppColors.primary),
              onPressed: _sendMessage,
            ),
          ],
        ),
      ),
    );
  }
}
