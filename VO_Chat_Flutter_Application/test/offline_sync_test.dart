import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:vo_chat/features/messaging/data/messaging_repository.dart';
import 'package:vo_chat/features/messaging/data/socket_service.dart';
import 'package:vo_chat/features/messaging/domain/models/chat_message.dart';
import 'package:vo_chat/features/messaging/presentation/providers/chat_provider.dart';

class MockSyncMessagingRepository implements MessagingRepository {
  List<ChatMessage> serverMessages = [];
  int lastRequestedSinceSequence = -1;
  int syncCallCount = 0;

  @override
  Future<List<ChatMessage>> getMessages(
    String conversationId, {
    int limit = 50,
    int? beforeSequence,
    required String currentUserId,
  }) async {
    return serverMessages;
  }

  @override
  Future<List<ChatMessage>> syncMessages(
    String conversationId, {
    required int sinceSequence,
    required String currentUserId,
    int limit = 100,
  }) async {
    syncCallCount++;
    lastRequestedSinceSequence = sinceSequence;
    return serverMessages.where((m) => m.sequenceNumber > sinceSequence).toList();
  }

  @override
  Future<ChatMessage> sendMessageRest({
    required String id,
    required String conversationId,
    required String payload,
    String envelopeType = 'text',
    required String currentUserId,
  }) async {
    throw UnimplementedError();
  }
}

class MockSyncSocketService implements SocketService {
  @override
  bool isConnected = true;

  final msgCtrl = StreamController<Map<String, dynamic>>.broadcast();
  final statusCtrl = StreamController<Map<String, dynamic>>.broadcast();

  String? lastAckedId;
  String? lastAckedStatus;

  @override
  Stream<Map<String, dynamic>> get onNewMessage => msgCtrl.stream;

  @override
  Stream<Map<String, dynamic>> get onStatusChange => statusCtrl.stream;

  @override
  void connect(String authToken) {}

  @override
  void disconnect() {}

  @override
  void joinConversation(String conversationId) {}

  @override
  void sendMessage(Map<String, dynamic> message, {Function(dynamic)? onAck}) {}

  @override
  void acknowledgeStatus(String messageId, String conversationId, String status) {
    lastAckedId = messageId;
    lastAckedStatus = status;
  }

  void dispose() {
    msgCtrl.close();
    statusCtrl.close();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Phase 6 Offline Message Synchronization Tests', () {
    late MockSyncMessagingRepository repository;
    late MockSyncSocketService socketService;
    late ChatProvider chatProvider;

    final testConvId = 'conv-sync-100';
    final currentUserId = 'user-me-1';
    final partnerUserId = 'user-partner-2';

    setUp(() {
      repository = MockSyncMessagingRepository();
      socketService = MockSyncSocketService();
      chatProvider = ChatProvider(
        repository: repository,
        socketService: socketService,
      );
    });

    tearDown(() {
      chatProvider.dispose();
      socketService.dispose();
    });

    test('syncOfflineMessages requests messages with sinceSequence matching last known sequence', () async {
      // Seed 2 messages in initial chat
      repository.serverMessages = [
        ChatMessage(
          id: 'msg-1',
          conversationId: testConvId,
          senderId: partnerUserId,
          sequenceNumber: 1,
          payload: 'Hello from before',
          clientTimestamp: DateTime.now().subtract(const Duration(minutes: 5)),
          deliveryStatus: MessageDeliveryStatus.delivered,
          isMe: false,
        ),
        ChatMessage(
          id: 'msg-2',
          conversationId: testConvId,
          senderId: currentUserId,
          sequenceNumber: 2,
          payload: 'My response',
          clientTimestamp: DateTime.now().subtract(const Duration(minutes: 4)),
          deliveryStatus: MessageDeliveryStatus.sent,
          isMe: true,
        ),
      ];

      chatProvider.initChat(
        testConvId,
        currentUserId,
        partnerUserId: partnerUserId,
        isConcealed: true,
      );
      await chatProvider.revealAndDecryptMessages();

      expect(chatProvider.messages.length, 2);

      // Add offline messages on server (sequence 3 and 4)
      repository.serverMessages.addAll([
        ChatMessage(
          id: 'msg-3',
          conversationId: testConvId,
          senderId: partnerUserId,
          sequenceNumber: 3,
          payload: 'Offline message 1',
          clientTimestamp: DateTime.now().subtract(const Duration(minutes: 2)),
          deliveryStatus: MessageDeliveryStatus.sent,
          isMe: false,
        ),
        ChatMessage(
          id: 'msg-4',
          conversationId: testConvId,
          senderId: partnerUserId,
          sequenceNumber: 4,
          payload: 'Offline message 2',
          clientTimestamp: DateTime.now().subtract(const Duration(minutes: 1)),
          deliveryStatus: MessageDeliveryStatus.sent,
          isMe: false,
        ),
      ]);

      // Trigger offline synchronization
      await chatProvider.syncOfflineMessages();

      expect(repository.syncCallCount, 1);
      expect(repository.lastRequestedSinceSequence, 2);
      expect(chatProvider.messages.length, 4);
      expect(chatProvider.messages[2].payload, 'Offline message 1');
      expect(chatProvider.messages[3].payload, 'Offline message 2');
      expect(socketService.lastAckedId, 'msg-4');
      expect(socketService.lastAckedStatus, 'read');
    });

    test('syncOfflineMessages strictly respects SCV: when CONCEALED, no plaintext is held in memory', () async {
      repository.serverMessages = [
        ChatMessage(
          id: 'msg-sec-1',
          conversationId: testConvId,
          senderId: partnerUserId,
          sequenceNumber: 1,
          payload: 'Super secret offline message',
          clientTimestamp: DateTime.now(),
          deliveryStatus: MessageDeliveryStatus.sent,
          isMe: false,
        ),
      ];

      // Initialize in CONCEALED state (SCV enabled)
      chatProvider.initChat(
        testConvId,
        currentUserId,
        partnerUserId: partnerUserId,
        isConcealed: true,
      );

      expect(chatProvider.isConcealed, true);
      expect(chatProvider.messages, isEmpty);

      // Trigger offline sync while concealed
      await chatProvider.syncOfflineMessages();

      // Zero-plaintext verification: messages MUST NOT be added to memory while concealed!
      expect(chatProvider.messages, isEmpty);
    });

    test('syncOfflineMessages handles empty sync result gracefully without notifying errors', () async {
      chatProvider.initChat(testConvId, currentUserId);
      await chatProvider.loadMessages();

      // No new messages on server
      await chatProvider.syncOfflineMessages();

      expect(chatProvider.messages, isEmpty);
      expect(chatProvider.isLoading, false);
    });
  });
}
