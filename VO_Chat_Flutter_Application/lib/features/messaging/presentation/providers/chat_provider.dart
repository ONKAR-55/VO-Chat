import 'dart:async';
import 'package:flutter/foundation.dart';
import '../../data/messaging_repository.dart';
import '../../data/socket_service.dart';
import '../../domain/models/chat_message.dart';

class ChatProvider extends ChangeNotifier {
  final MessagingRepository repository;
  final SocketService socketService;

  List<ChatMessage> _messages = [];
  bool _isLoading = false;
  bool _isSending = false;
  String? _conversationId;
  String? _currentUserId;
  StreamSubscription? _msgSub;
  StreamSubscription? _statusSub;

  ChatProvider({
    required this.repository,
    required this.socketService,
  });

  List<ChatMessage> get messages => _messages;
  bool get isLoading => _isLoading;
  bool get isSending => _isSending;

  void initChat(String conversationId, String currentUserId) {
    _conversationId = conversationId;
    _currentUserId = currentUserId;
    _messages = [];

    // Join room on realtime socket
    socketService.joinConversation(conversationId);

    // Listen for incoming messages
    _msgSub?.cancel();
    _msgSub = socketService.onNewMessage.listen((data) {
      final msgConvId = data['conversation_id'] ?? data['conversationId'];
      if (msgConvId == _conversationId) {
        final newMsg = ChatMessage.fromJson(data, currentUserId: _currentUserId!);
        final exists = _messages.any((m) => m.id == newMsg.id);
        if (!exists) {
          _messages.add(newMsg);
          notifyListeners();

          // Acknowledge delivered/read
          if (!newMsg.isMe) {
            socketService.acknowledgeStatus(newMsg.id, _conversationId!, 'read');
          }
        }
      }
    });

    // Listen for delivery status receipts
    _statusSub?.cancel();
    _statusSub = socketService.onStatusChange.listen((data) {
      final msgId = data['messageId'] as String?;
      final status = data['status'] as String?;
      if (msgId != null && status != null) {
        final index = _messages.indexWhere((m) => m.id == msgId);
        if (index >= 0) {
          _messages[index] = _messages[index].copyWith(
            deliveryStatus: MessageDeliveryStatus.fromString(status),
          );
          notifyListeners();
        }
      }
    });

    loadMessages();
  }

  Future<void> loadMessages() async {
    if (_conversationId == null || _currentUserId == null) return;
    _isLoading = true;
    notifyListeners();

    try {
      _messages = await repository.getMessages(
        _conversationId!,
        currentUserId: _currentUserId!,
      );
    } catch (_) {
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> sendMessage(String text) async {
    if (text.trim().isEmpty || _conversationId == null || _currentUserId == null) return;

    final clientMsgId = 'msg_${DateTime.now().millisecondsSinceEpoch}_${_messages.length}';
    final now = DateTime.now();

    // Optimistic local update
    final optimisticMsg = ChatMessage(
      id: clientMsgId,
      conversationId: _conversationId!,
      senderId: _currentUserId!,
      sequenceNumber: _messages.isNotEmpty ? _messages.last.sequenceNumber + 1 : 1,
      payload: text.trim(),
      clientTimestamp: now,
      deliveryStatus: MessageDeliveryStatus.sending,
      isMe: true,
    );

    _messages.add(optimisticMsg);
    _isSending = true;
    notifyListeners();

    final payloadMap = {
      'id': clientMsgId,
      'conversationId': _conversationId,
      'payload': text.trim(),
      'envelopeType': 'text',
      'clientTimestamp': now.toIso8601String(),
    };

    if (socketService.isConnected) {
      socketService.sendMessage(payloadMap, onAck: (res) {
        _isSending = false;
        if (res is Map && res['success'] == true) {
          final saved = res['message'] as Map<String, dynamic>;
          final index = _messages.indexWhere((m) => m.id == clientMsgId);
          if (index >= 0) {
            _messages[index] = ChatMessage.fromJson(saved, currentUserId: _currentUserId!);
            notifyListeners();
          }
        } else {
          _markFailed(clientMsgId);
        }
      });
    } else {
      // Fallback to REST API
      try {
        final saved = await repository.sendMessageRest(
          id: clientMsgId,
          conversationId: _conversationId!,
          payload: text.trim(),
          currentUserId: _currentUserId!,
        );
        final index = _messages.indexWhere((m) => m.id == clientMsgId);
        if (index >= 0) {
          _messages[index] = saved;
          notifyListeners();
        }
      } catch (_) {
        _markFailed(clientMsgId);
      } finally {
        _isSending = false;
        notifyListeners();
      }
    }
  }

  void _markFailed(String id) {
    final index = _messages.indexWhere((m) => m.id == id);
    if (index >= 0) {
      _messages[index] = _messages[index].copyWith(deliveryStatus: MessageDeliveryStatus.failed);
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _msgSub?.cancel();
    _statusSub?.cancel();
    super.dispose();
  }
}
