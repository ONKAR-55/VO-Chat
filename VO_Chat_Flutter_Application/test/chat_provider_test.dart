import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:vo_chat/features/messaging/data/messaging_repository.dart';
import 'package:vo_chat/features/messaging/data/socket_service.dart';
import 'package:vo_chat/features/messaging/domain/models/chat_message.dart';
import 'package:vo_chat/features/messaging/presentation/providers/chat_provider.dart';

class FakeMessagingRepository implements MessagingRepository {
  List<ChatMessage> mockMessages = [];
  ChatMessage? lastSentRest;

  @override
  Future<List<ChatMessage>> getMessages(
    String conversationId, {
    int limit = 50,
    int? beforeSequence,
    required String currentUserId,
  }) async {
    return mockMessages;
  }

  @override
  Future<List<ChatMessage>> syncMessages(
    String conversationId, {
    required int sinceSequence,
    required String currentUserId,
    int limit = 100,
  }) async {
    return mockMessages.where((m) => m.sequenceNumber > sinceSequence).toList();
  }

  @override
  Future<ChatMessage> sendMessageRest({
    required String id,
    required String conversationId,
    required String payload,
    String envelopeType = 'text',
    required String currentUserId,
  }) async {
    final msg = ChatMessage(
      id: id,
      conversationId: conversationId,
      senderId: currentUserId,
      sequenceNumber: mockMessages.length + 1,
      payload: payload,
      envelopeType: envelopeType,
      clientTimestamp: DateTime.now(),
      deliveryStatus: MessageDeliveryStatus.sent,
      isMe: true,
    );
    lastSentRest = msg;
    return msg;
  }
}

class FakeSocketService implements SocketService {
  @override
  bool isConnected = false;

  final messageController = StreamController<Map<String, dynamic>>.broadcast();
  final statusController = StreamController<Map<String, dynamic>>.broadcast();

  String? lastJoinedConversationId;
  Map<String, dynamic>? lastSentPayload;
  String? lastAckedMessageId;
  String? lastAckedStatus;

  @override
  Stream<Map<String, dynamic>> get onNewMessage => messageController.stream;

  @override
  Stream<Map<String, dynamic>> get onStatusChange => statusController.stream;

  @override
  void connect(String authToken) {
    isConnected = true;
  }

  @override
  void disconnect() {
    isConnected = false;
  }

  @override
  void joinConversation(String conversationId) {
    lastJoinedConversationId = conversationId;
  }

  @override
  void sendMessage(Map<String, dynamic> message, {Function(dynamic)? onAck}) {
    lastSentPayload = message;
    if (isConnected) {
      onAck?.call({
        'success': true,
        'message': {
          'id': message['id'],
          'conversation_id': message['conversationId'],
          'sender_id': 'user-1',
          'sequence_number': 10,
          'payload': message['payload'],
          'envelope_type': message['envelopeType'] ?? 'text',
          'delivery_status': 'sent',
          'client_timestamp': message['clientTimestamp'],
          'created_at': DateTime.now().toIso8601String(),
        },
      });
    } else {
      onAck?.call({'success': false, 'error': 'Disconnected'});
    }
  }

  @override
  void acknowledgeStatus(String messageId, String conversationId, String status) {
    lastAckedMessageId = messageId;
    lastAckedStatus = status;
  }

  void dispose() {
    messageController.close();
    statusController.close();
  }
}

void main() {
  late FakeMessagingRepository fakeRepo;
  late FakeSocketService fakeSocket;
  late ChatProvider chatProvider;

  setUp(() {
    fakeRepo = FakeMessagingRepository();
    fakeSocket = FakeSocketService();
    chatProvider = ChatProvider(
      repository: fakeRepo,
      socketService: fakeSocket,
    );
  });

  tearDown(() {
    chatProvider.dispose();
    fakeSocket.dispose();
  });

  group('ChatProvider Tests', () {
    test('initChat joins conversation room and loads messages', () async {
      fakeRepo.mockMessages = [
        ChatMessage(
          id: 'msg-existing-1',
          conversationId: 'conv-100',
          senderId: 'user-2',
          sequenceNumber: 1,
          payload: 'Welcome!',
          clientTimestamp: DateTime.now(),
          deliveryStatus: MessageDeliveryStatus.delivered,
          isMe: false,
        ),
      ];

      chatProvider.initChat('conv-100', 'user-1');

      expect(fakeSocket.lastJoinedConversationId, 'conv-100');
      // Await load messages async completion
      await Future<void>.delayed(const Duration(milliseconds: 10));

      expect(chatProvider.messages.length, 1);
      expect(chatProvider.messages.first.id, 'msg-existing-1');
      expect(chatProvider.messages.first.payload, 'Welcome!');
    });

    test('sendMessage via realtime socket updates state to sent on ack', () async {
      fakeSocket.isConnected = true;
      chatProvider.initChat('conv-100', 'user-1');
      await Future<void>.delayed(const Duration(milliseconds: 10));

      await chatProvider.sendMessage('Hello realtime world');

      expect(chatProvider.messages.length, 1);
      expect(chatProvider.messages.first.payload, 'Hello realtime world');
      expect(chatProvider.messages.first.deliveryStatus, MessageDeliveryStatus.sent);
      expect(fakeSocket.lastSentPayload?['payload'], 'Hello realtime world');
    });

    test('sendMessage falls back to REST API when socket is disconnected', () async {
      fakeSocket.isConnected = false;
      chatProvider.initChat('conv-100', 'user-1');
      await Future<void>.delayed(const Duration(milliseconds: 10));

      await chatProvider.sendMessage('Fallback message');

      expect(chatProvider.messages.length, 1);
      expect(chatProvider.messages.first.payload, 'Fallback message');
      expect(chatProvider.messages.first.deliveryStatus, MessageDeliveryStatus.sent);
      expect(fakeRepo.lastSentRest?.payload, 'Fallback message');
    });

    test('incoming socket message appends to list and sends read ack for partner message', () async {
      chatProvider.initChat('conv-100', 'user-1');
      await Future<void>.delayed(const Duration(milliseconds: 10));

      fakeSocket.messageController.add({
        'id': 'msg-incoming-42',
        'conversation_id': 'conv-100',
        'sender_id': 'user-2',
        'sequence_number': 2,
        'payload': 'Hey there!',
        'envelope_type': 'text',
        'delivery_status': 'sent',
        'client_timestamp': DateTime.now().toIso8601String(),
        'created_at': DateTime.now().toIso8601String(),
      });

      await Future<void>.delayed(const Duration(milliseconds: 10));

      expect(chatProvider.messages.length, 1);
      expect(chatProvider.messages.first.id, 'msg-incoming-42');
      expect(chatProvider.messages.first.payload, 'Hey there!');
      expect(fakeSocket.lastAckedMessageId, 'msg-incoming-42');
      expect(fakeSocket.lastAckedStatus, 'read');
    });

    test('status update event updates message delivery status', () async {
      chatProvider.initChat('conv-100', 'user-1');
      fakeRepo.mockMessages = [
        ChatMessage(
          id: 'msg-tracked',
          conversationId: 'conv-100',
          senderId: 'user-1',
          sequenceNumber: 1,
          payload: 'Track my delivery',
          clientTimestamp: DateTime.now(),
          deliveryStatus: MessageDeliveryStatus.sent,
          isMe: true,
        ),
      ];
      await chatProvider.loadMessages();

      expect(chatProvider.messages.first.deliveryStatus, MessageDeliveryStatus.sent);

      fakeSocket.statusController.add({
        'messageId': 'msg-tracked',
        'status': 'read',
      });

      await Future<void>.delayed(const Duration(milliseconds: 10));

      expect(chatProvider.messages.first.deliveryStatus, MessageDeliveryStatus.read);
    });
  });
}
