import 'dart:async';
import 'package:flutter/foundation.dart';
import '../../../../core/crypto/e2ee_engine.dart';
import '../../data/key_bundles_remote_data_source.dart';
import '../../data/messaging_repository.dart';
import '../../data/socket_service.dart';
import '../../domain/models/chat_message.dart';

class ChatProvider extends ChangeNotifier {
  final MessagingRepository repository;
  final SocketService socketService;
  final E2eeEngine? e2eeEngine;
  final KeyBundlesRemoteDataSource? keyBundlesSource;

  List<ChatMessage> _messages = [];
  bool _isLoading = false;
  bool _isSending = false;
  bool _isConcealed = false;
  String? _conversationId;
  String? _currentUserId;
  String? _partnerUserId;
  StreamSubscription? _msgSub;
  StreamSubscription? _statusSub;

  ChatProvider({
    required this.repository,
    required this.socketService,
    this.e2eeEngine,
    this.keyBundlesSource,
  });

  List<ChatMessage> get messages => _messages;
  bool get isLoading => _isLoading;
  bool get isSending => _isSending;
  bool get isConcealed => _isConcealed;

  void initChat(
    String conversationId,
    String currentUserId, {
    String? partnerUserId,
    bool isConcealed = false,
  }) {
    _conversationId = conversationId;
    _currentUserId = currentUserId;
    _partnerUserId = partnerUserId;
    _isConcealed = isConcealed;
    _messages = [];

    // Join room on realtime socket
    socketService.joinConversation(conversationId);

    // Listen for incoming messages
    _msgSub?.cancel();
    _msgSub = socketService.onNewMessage.listen((data) async {
      final msgConvId = data['conversation_id'] ?? data['conversationId'];
      if (msgConvId == _conversationId) {
        var newMsg = ChatMessage.fromJson(data, currentUserId: _currentUserId!);
        final exists = _messages.any((m) => m.id == newMsg.id);
        if (!exists) {
          // If conversation is revealed, decrypt and display
          if (!_isConcealed) {
            if (e2eeEngine != null && !newMsg.isMe) {
              try {
                final decrypted = await e2eeEngine!.decryptPayload(
                  conversationId: _conversationId!,
                  envelopeRaw: newMsg.payload,
                );
                newMsg = newMsg.copyWith(payload: decrypted);
              } catch (_) {}
            }
            _messages.add(newMsg);
            notifyListeners();
          }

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

    if (!_isConcealed) {
      loadMessages();
    }
  }

  Future<void> revealAndDecryptMessages() async {
    _isConcealed = false;
    notifyListeners();
    await loadMessages();
  }

  void concealMessages() {
    _isConcealed = true;
    _messages = []; // Immediately purge decrypted plaintext from memory
    notifyListeners();
  }

  void clearHistory() {
    _messages = [];
    notifyListeners();
  }

  Future<void> loadMessages() async {
    if (_conversationId == null || _currentUserId == null) return;
    _isLoading = true;
    notifyListeners();

    try {
      final rawMessages = await repository.getMessages(
        _conversationId!,
        currentUserId: _currentUserId!,
      );

      if (e2eeEngine != null) {
        _messages = await Future.wait(rawMessages.map((m) async {
          try {
            final decrypted = await e2eeEngine!.decryptPayload(
              conversationId: _conversationId!,
              envelopeRaw: m.payload,
            );
            return m.copyWith(payload: decrypted);
          } catch (_) {
            return m;
          }
        }));
      } else {
        _messages = List.from(rawMessages);
      }
    } catch (_) {
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Synchronizes offline messages received while app was in background or disconnected.
  /// Strictly respects SCV: if the conversation is concealed, incoming messages
  /// are not decrypted or held in plaintext memory.
  Future<void> syncOfflineMessages() async {
    if (_conversationId == null || _currentUserId == null) return;

    final lastSequence = _messages.isNotEmpty
        ? _messages.map((m) => m.sequenceNumber).reduce((a, b) => a > b ? a : b)
        : 0;

    try {
      final newMessages = await repository.syncMessages(
        _conversationId!,
        sinceSequence: lastSequence,
        currentUserId: _currentUserId!,
      );

      if (newMessages.isEmpty) return;

      // If concealed, do NOT decrypt or load plaintext into memory (SCV Fail-Closed guarantee)
      if (_isConcealed) {
        return;
      }

      for (var msg in newMessages) {
        final exists = _messages.any((m) => m.id == msg.id);
        if (!exists) {
          if (e2eeEngine != null && !msg.isMe) {
            try {
              final decrypted = await e2eeEngine!.decryptPayload(
                conversationId: _conversationId!,
                envelopeRaw: msg.payload,
              );
              msg = msg.copyWith(payload: decrypted);
            } catch (_) {}
          }
          _messages.add(msg);

          if (!msg.isMe) {
            socketService.acknowledgeStatus(msg.id, _conversationId!, 'read');
          }
        }
      }
      _messages.sort((a, b) => a.sequenceNumber.compareTo(b.sequenceNumber));
      notifyListeners();
    } catch (_) {}
  }

  Future<void> sendMessage(String text) async {
    if (text.trim().isEmpty || _conversationId == null || _currentUserId == null) return;

    final clientMsgId = 'msg_${DateTime.now().millisecondsSinceEpoch}_${_messages.length}';
    final now = DateTime.now();

    // Optimistic local update using plaintext for immediate display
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

    // Prepare wire payload (opaque encrypted ciphertext envelope if E2EE enabled)
    var wirePayload = text.trim();
    if (e2eeEngine != null && _partnerUserId != null) {
      try {
        final existingSession = await e2eeEngine!.keyStore.getSession(_conversationId!);
        if (existingSession == null && keyBundlesSource != null) {
          final bundles = await keyBundlesSource!.getPrekeyBundles(_partnerUserId!);
          if (bundles.isNotEmpty) {
            await e2eeEngine!.initiateOutboundSession(
              conversationId: _conversationId!,
              recipientBundle: bundles.first,
            );
          }
        }

        wirePayload = await e2eeEngine!.encryptPayload(
          conversationId: _conversationId!,
          plaintext: text.trim(),
        );
      } catch (_) {
        // If key exchange is not yet ready, send fallback
      }
    }

    final payloadMap = {
      'id': clientMsgId,
      'conversationId': _conversationId,
      'payload': wirePayload,
      'envelopeType': 'encrypted_text',
      'clientTimestamp': now.toIso8601String(),
    };

    if (socketService.isConnected) {
      socketService.sendMessage(payloadMap, onAck: (res) {
        _isSending = false;
        if (res is Map && res['success'] == true) {
          final index = _messages.indexWhere((m) => m.id == clientMsgId);
          if (index >= 0) {
            _messages[index] = _messages[index].copyWith(
              deliveryStatus: MessageDeliveryStatus.sent,
            );
            notifyListeners();
          }
        } else {
          _markFailed(clientMsgId);
        }
      });
    } else {
      // Fallback to REST API
      try {
        await repository.sendMessageRest(
          id: clientMsgId,
          conversationId: _conversationId!,
          payload: wirePayload,
          envelopeType: 'encrypted_text',
          currentUserId: _currentUserId!,
        );
        final index = _messages.indexWhere((m) => m.id == clientMsgId);
        if (index >= 0) {
          _messages[index] = _messages[index].copyWith(
            deliveryStatus: MessageDeliveryStatus.sent,
          );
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
