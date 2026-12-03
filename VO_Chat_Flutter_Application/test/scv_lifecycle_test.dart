import 'dart:async';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vo_chat/core/security/biometric_auth_service.dart';
import 'package:vo_chat/features/messaging/data/messaging_repository.dart';
import 'package:vo_chat/features/messaging/data/socket_service.dart';
import 'package:vo_chat/features/messaging/domain/models/chat_message.dart';
import 'package:vo_chat/features/messaging/presentation/providers/chat_provider.dart';
import 'package:vo_chat/features/scv/data/scv_settings_service.dart';
import 'package:vo_chat/features/scv/presentation/controllers/scv_controller.dart';

class FakeBiometricAuthService implements BiometricAuthService {
  bool canAuth = true;
  bool authSuccess = true;
  bool shouldThrow = false;
  int authCallCount = 0;

  @override
  Future<bool> canAuthenticate() async => canAuth;

  @override
  Future<bool> authenticate({required String localizedReason}) async {
    authCallCount++;
    if (shouldThrow) {
      throw Exception('Biometric sensor hardware failure');
    }
    return authSuccess;
  }
}

class FakeMessagingRepo implements MessagingRepository {
  List<ChatMessage> storedMessages = [];

  @override
  Future<List<ChatMessage>> getMessages(
    String conversationId, {
    int limit = 50,
    int? beforeSequence,
    required String currentUserId,
  }) async {
    return storedMessages;
  }

  @override
  Future<List<ChatMessage>> syncMessages(
    String conversationId, {
    required int sinceSequence,
    required String currentUserId,
    int limit = 100,
  }) async {
    return storedMessages.where((m) => m.sequenceNumber > sinceSequence).toList();
  }

  @override
  Future<ChatMessage> sendMessageRest({
    required String id,
    required String conversationId,
    required String payload,
    String envelopeType = 'text',
    required String currentUserId,
  }) async {
    return ChatMessage(
      id: id,
      conversationId: conversationId,
      senderId: currentUserId,
      sequenceNumber: 1,
      payload: payload,
      clientTimestamp: DateTime.now(),
      deliveryStatus: MessageDeliveryStatus.sent,
      isMe: true,
    );
  }
}

class FakeSocket implements SocketService {
  final messageCtrl = StreamController<Map<String, dynamic>>.broadcast();
  final statusCtrl = StreamController<Map<String, dynamic>>.broadcast();

  @override
  bool get isConnected => true;
  @override
  Stream<Map<String, dynamic>> get onNewMessage => messageCtrl.stream;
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
  void acknowledgeStatus(String messageId, String conversationId, String status) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Phase 5 Secure Chat Visibility (SCV) Lifecycle Tests', () {
    late FakeBiometricAuthService fakeBio;
    late ScvController scvController;
    late FakeMessagingRepo fakeRepo;
    late FakeSocket fakeSocket;
    late ChatProvider chatProvider;

    setUp(() {
      fakeBio = FakeBiometricAuthService();
      scvController = ScvController(biometricService: fakeBio);
      fakeRepo = FakeMessagingRepo();
      fakeSocket = FakeSocket();
      chatProvider = ChatProvider(
        repository: fakeRepo,
        socketService: fakeSocket,
      );
    });

    tearDown(() {
      scvController.dispose();
      chatProvider.dispose();
    });

    test('SCV Disabled conversation initializes directly into revealed/normal state', () {
      scvController.initialize(false);

      expect(scvController.isScvEnabled, isFalse);
      expect(scvController.state, ScvState.disabled);
      expect(scvController.isRevealed, isTrue);
      expect(scvController.isConcealed, isFalse);
    });

    test('SCV Enabled conversation initializes into CONCEALED state (Mandatory Test 1)', () {
      scvController.initialize(true);

      expect(scvController.isScvEnabled, isTrue);
      expect(scvController.state, ScvState.concealed);
      expect(scvController.isConcealed, isTrue);
      expect(scvController.isRevealed, isFalse);
    });

    test('Failed biometric authentication keeps content CONCEALED (Mandatory Test 2)', () async {
      scvController.initialize(true);
      fakeBio.authSuccess = false;

      final success = await scvController.requestReveal();

      expect(success, isFalse);
      expect(scvController.state, ScvState.concealed);
      expect(scvController.isConcealed, isTrue);
      expect(scvController.errorMessage, isNotNull);
    });

    test('Biometric hardware exception fails closed to CONCEALED (Mandatory Test 11)', () async {
      scvController.initialize(true);
      fakeBio.shouldThrow = true;

      final success = await scvController.requestReveal();

      expect(success, isFalse);
      expect(scvController.state, ScvState.concealed);
      expect(scvController.isConcealed, isTrue);
    });

    test('Successful biometric authentication transitions to REVEALED (Mandatory Test 3)', () async {
      scvController.initialize(true);
      fakeBio.authSuccess = true;

      final success = await scvController.requestReveal();

      expect(success, isTrue);
      expect(scvController.state, ScvState.revealed);
      expect(scvController.isRevealed, isTrue);
      expect(scvController.isConcealed, isFalse);
    });

    test('While CONCEALED, incoming messages are NOT decrypted or stored in plaintext memory (Mandatory Test 4)', () async {
      chatProvider.initChat(
        'conv-scv-1',
        'user-me',
        partnerUserId: 'user-partner',
        isConcealed: true,
      );

      // Verify chat provider has 0 messages in memory
      expect(chatProvider.messages.isEmpty, isTrue);

      // Partner sends a message while recipient has chat concealed
      fakeSocket.messageCtrl.add({
        'id': 'msg-confidential-1',
        'conversation_id': 'conv-scv-1',
        'sender_id': 'user-partner',
        'sequence_number': 1,
        'payload': 'Secret classified text',
        'client_timestamp': DateTime.now().toIso8601String(),
      });

      await Future<void>.delayed(const Duration(milliseconds: 10));

      // Messages must remain concealed and absent from UI state
      expect(chatProvider.messages.isEmpty, isTrue);
    });

    test('Revealing chat decrypts and populates message history', () async {
      fakeRepo.storedMessages = [
        ChatMessage(
          id: 'msg-stored-1',
          conversationId: 'conv-scv-1',
          senderId: 'user-partner',
          sequenceNumber: 1,
          payload: 'Revealed secret text',
          clientTimestamp: DateTime.now(),
          deliveryStatus: MessageDeliveryStatus.delivered,
          isMe: false,
        ),
      ];

      chatProvider.initChat(
        'conv-scv-1',
        'user-me',
        isConcealed: true,
      );

      expect(chatProvider.messages.isEmpty, isTrue);

      // User authenticates
      await chatProvider.revealAndDecryptMessages();

      expect(chatProvider.messages.length, 1);
      expect(chatProvider.messages.first.payload, 'Revealed secret text');
    });

    test('Leaving conversation purges plaintext from memory (Mandatory Test 5)', () async {
      chatProvider.initChat(
        'conv-scv-1',
        'user-me',
        isConcealed: false,
      );
      chatProvider.messages.add(
        ChatMessage(
          id: 'msg-active',
          conversationId: 'conv-scv-1',
          senderId: 'user-me',
          sequenceNumber: 1,
          payload: 'Temporary plaintext',
          clientTimestamp: DateTime.now(),
          isMe: true,
        ),
      );

      expect(chatProvider.messages.isNotEmpty, isTrue);

      // User exits conversation
      chatProvider.concealMessages();

      expect(chatProvider.messages.isEmpty, isTrue);
      expect(chatProvider.isConcealed, isTrue);
    });

    test('App backgrounding / pausing immediately conceals revealed chat (Mandatory Test 6)', () async {
      scvController.initialize(true);
      fakeBio.authSuccess = true;
      await scvController.requestReveal();
      expect(scvController.isRevealed, isTrue);

      // User switches apps or receives a phone call
      scvController.didChangeAppLifecycleState(AppLifecycleState.paused);

      expect(scvController.state, ScvState.concealed);
      expect(scvController.isConcealed, isTrue);
    });

    test('App inactive state (app switcher / notification tray) conceals immediately (Mandatory Test 7)', () async {
      scvController.initialize(true);
      fakeBio.authSuccess = true;
      await scvController.requestReveal();
      expect(scvController.isRevealed, isTrue);

      scvController.didChangeAppLifecycleState(AppLifecycleState.inactive);

      expect(scvController.state, ScvState.concealed);
      expect(scvController.isConcealed, isTrue);
    });

    test('Manual lock button re-conceals immediately', () async {
      scvController.initialize(true);
      fakeBio.authSuccess = true;
      await scvController.requestReveal();
      expect(scvController.isRevealed, isTrue);

      scvController.conceal();

      expect(scvController.state, ScvState.concealed);
      expect(scvController.isConcealed, isTrue);
    });

    test('After locking the device timeout ignores transient inactive and conceals on screen lock/pause', () async {
      scvController.updateSessionTimeout(ScvSessionTimeout.afterDeviceLock);
      scvController.initialize(true);
      fakeBio.authSuccess = true;
      await scvController.requestReveal();
      expect(scvController.isRevealed, isTrue);

      // Transient inactive (e.g. notification shade / permission prompt) keeps chat revealed
      scvController.didChangeAppLifecycleState(AppLifecycleState.inactive);
      expect(scvController.isRevealed, isTrue);

      // Device screen lock / paused state immediately conceals
      scvController.didChangeAppLifecycleState(AppLifecycleState.paused);
      expect(scvController.state, ScvState.concealed);
      expect(scvController.isConcealed, isTrue);
    });

    test('Timed session timeout conceals only after configured duration elapses', () async {
      var currentTime = DateTime(2026, 12, 3, 12, 0, 0);
      final timedController = ScvController(
        biometricService: fakeBio,
        sessionTimeout: ScvSessionTimeout.oneMinute,
        nowProvider: () => currentTime,
      );
      timedController.initialize(true);
      fakeBio.authSuccess = true;
      await timedController.requestReveal();
      expect(timedController.isRevealed, isTrue);

      // Pause and resume within 30 seconds -> remains revealed
      timedController.didChangeAppLifecycleState(AppLifecycleState.paused);
      currentTime = currentTime.add(const Duration(seconds: 30));
      timedController.didChangeAppLifecycleState(AppLifecycleState.resumed);
      expect(timedController.isRevealed, isTrue);

      // Pause and resume after 90 seconds -> conceals
      timedController.didChangeAppLifecycleState(AppLifecycleState.paused);
      currentTime = currentTime.add(const Duration(seconds: 90));
      timedController.didChangeAppLifecycleState(AppLifecycleState.resumed);
      expect(timedController.isConcealed, isTrue);

      timedController.dispose();
    });
  });
}
