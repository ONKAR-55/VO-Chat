import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:vo_chat/core/crypto/e2ee_engine.dart';
import 'package:vo_chat/core/crypto/e2ee_key_store.dart';
import 'package:vo_chat/core/crypto/e2ee_models.dart';

class InMemoryE2eeKeyStore implements E2eeKeyStore {
  final Map<String, dynamic> _storage = {};

  @override
  Future<void> init() async {}

  @override
  Future<bool> hasIdentityKeys() async {
    return _storage.containsKey('vo_e2ee_ik_ed25519_pub');
  }

  @override
  Future<void> saveIdentityKeys({
    required List<int> ed25519Private,
    required List<int> ed25519Public,
    required List<int> x25519Private,
    required List<int> x25519Public,
  }) async {
    _storage['vo_e2ee_ik_ed25519_priv'] = ed25519Private;
    _storage['vo_e2ee_ik_ed25519_pub'] = ed25519Public;
    _storage['vo_e2ee_ik_x25519_priv'] = x25519Private;
    _storage['vo_e2ee_ik_x25519_pub'] = x25519Public;
  }

  @override
  Future<List<int>?> getIdentityEd25519Private() async => _storage['vo_e2ee_ik_ed25519_priv'];

  @override
  Future<List<int>?> getIdentityEd25519Public() async => _storage['vo_e2ee_ik_ed25519_pub'];

  @override
  Future<List<int>?> getIdentityX25519Private() async => _storage['vo_e2ee_ik_x25519_priv'];

  @override
  Future<List<int>?> getIdentityX25519Public() async => _storage['vo_e2ee_ik_x25519_pub'];

  @override
  Future<void> saveSignedPrekey({
    required int keyId,
    required List<int> privateKey,
    required List<int> publicKey,
    required List<int> signature,
  }) async {
    _storage['vo_e2ee_spk_id'] = keyId;
    _storage['vo_e2ee_spk_priv'] = privateKey;
    _storage['vo_e2ee_spk_pub'] = publicKey;
    _storage['vo_e2ee_spk_sig'] = signature;
  }

  @override
  Future<int?> getSignedPrekeyId() async => _storage['vo_e2ee_spk_id'];

  @override
  Future<List<int>?> getSignedPrekeyPrivate() async => _storage['vo_e2ee_spk_priv'];

  @override
  Future<List<int>?> getSignedPrekeyPublic() async => _storage['vo_e2ee_spk_pub'];

  @override
  Future<List<int>?> getSignedPrekeySignature() async => _storage['vo_e2ee_spk_sig'];

  @override
  Future<void> saveOneTimePrekeys(Map<int, Map<String, List<int>>> keys) async {
    final existing = _storage['vo_e2ee_otpks'] as Map<int, Map<String, List<int>>>? ?? {};
    existing.addAll(keys);
    _storage['vo_e2ee_otpks'] = existing;
  }

  @override
  Future<Map<int, List<int>>> getOneTimePrekeyPublicMap() async {
    final existing = _storage['vo_e2ee_otpks'] as Map<int, Map<String, List<int>>>? ?? {};
    return existing.map((k, v) => MapEntry(k, v['pub']!));
  }

  @override
  Future<List<int>?> consumeOneTimePrekeyPrivate(int keyId) async {
    final existing = _storage['vo_e2ee_otpks'] as Map<int, Map<String, List<int>>>? ?? {};
    if (!existing.containsKey(keyId)) return null;
    final priv = existing[keyId]!['priv'];
    existing.remove(keyId);
    return priv;
  }

  @override
  Future<void> saveSession(String conversationId, Map<String, dynamic> sessionState) async {
    _storage['vo_e2ee_sess_$conversationId'] = Map<String, dynamic>.from(sessionState);
  }

  @override
  Future<Map<String, dynamic>?> getSession(String conversationId) async {
    final sess = _storage['vo_e2ee_sess_$conversationId'];
    return sess != null ? Map<String, dynamic>.from(sess as Map) : null;
  }

  @override
  Future<void> removeSession(String conversationId) async {
    _storage.remove('vo_e2ee_sess_$conversationId');
  }
}

void main() {
  group('Phase 4 End-to-End Encryption Flow Tests', () {
    late InMemoryE2eeKeyStore aliceKeyStore;
    late InMemoryE2eeKeyStore bobKeyStore;
    late E2eeEngine aliceEngine;
    late E2eeEngine bobEngine;

    setUp(() async {
      aliceKeyStore = InMemoryE2eeKeyStore();
      bobKeyStore = InMemoryE2eeKeyStore();
      aliceEngine = E2eeEngine(keyStore: aliceKeyStore);
      bobEngine = E2eeEngine(keyStore: bobKeyStore);

      await aliceEngine.generateAndSaveInitialKeys(oneTimeKeyCount: 10);
      await bobEngine.generateAndSaveInitialKeys(oneTimeKeyCount: 10);
    });

    test('Initial key generation produces valid publishable bundle', () async {
      final bundle = await aliceEngine.exportPublishableBundle();

      expect(bundle['identityKey'], isNotEmpty);
      expect(bundle['signedPrekeyId'], 1);
      expect(bundle['signedPrekey'], isNotEmpty);
      expect(bundle['signedPrekeySignature'], isNotEmpty);
      final otpkList = bundle['oneTimePrekeys'] as List<dynamic>;
      expect(otpkList.length, 10);
    });

    test('Bob establishes outbound session and Alice decrypts inbound message (X3DH)', () async {
      const convId = 'conv-alice-bob-1';

      // 1. Alice exports bundle (simulating server prekey bundle)
      final aliceBundleRaw = await aliceEngine.exportPublishableBundle();
      final aliceDeviceBundle = DeviceKeyBundleModel(
        deviceId: 'alice-device-1',
        identityKey: aliceBundleRaw['identityKey'] as String,
        signedPrekeyId: aliceBundleRaw['signedPrekeyId'] as int,
        signedPrekey: aliceBundleRaw['signedPrekey'] as String,
        signedPrekeySignature: aliceBundleRaw['signedPrekeySignature'] as String,
        oneTimePrekey: OneTimePrekeyModel(
          keyId: 1,
          publicKey: (aliceBundleRaw['oneTimePrekeys'] as List).first['publicKey'] as String,
        ),
      );

      // 2. Bob initiates outbound session with Alice
      await bobEngine.initiateOutboundSession(
        conversationId: convId,
        recipientBundle: aliceDeviceBundle,
      );

      // 3. Bob encrypts secret plaintext
      const secretMessage = 'Secret VO Chat message: Meet me at midnight!';
      final encryptedEnvelopeRaw = await bobEngine.encryptPayload(
        conversationId: convId,
        plaintext: secretMessage,
      );

      // Verify wire payload is opaque ciphertext JSON
      expect(encryptedEnvelopeRaw, contains('ciphertext'));
      expect(encryptedEnvelopeRaw, contains('nonce'));
      expect(encryptedEnvelopeRaw, contains('mac'));
      expect(encryptedEnvelopeRaw, isNot(contains(secretMessage)));

      // 4. Alice receives envelope and decrypts it
      final decryptedMessage = await aliceEngine.decryptPayload(
        conversationId: convId,
        envelopeRaw: encryptedEnvelopeRaw,
      );

      expect(decryptedMessage, equals(secretMessage));

      // 5. Verify Alice consumed her OTPK #1 (cannot be re-consumed)
      final reConsumed = await aliceKeyStore.consumeOneTimePrekeyPrivate(1);
      expect(reConsumed, isNull);
    });

    test('Subsequent messaging advances ratchet and preserves confidentiality', () async {
      const convId = 'conv-alice-bob-multi';

      // Setup session
      final aliceBundleRaw = await aliceEngine.exportPublishableBundle();
      final aliceDeviceBundle = DeviceKeyBundleModel(
        deviceId: 'alice-device-1',
        identityKey: aliceBundleRaw['identityKey'] as String,
        signedPrekeyId: aliceBundleRaw['signedPrekeyId'] as int,
        signedPrekey: aliceBundleRaw['signedPrekey'] as String,
        signedPrekeySignature: aliceBundleRaw['signedPrekeySignature'] as String,
      );

      await bobEngine.initiateOutboundSession(
        conversationId: convId,
        recipientBundle: aliceDeviceBundle,
      );

      // Message 1 from Bob
      final env1 = await bobEngine.encryptPayload(conversationId: convId, plaintext: 'Msg 1 from Bob');
      final dec1 = await aliceEngine.decryptPayload(conversationId: convId, envelopeRaw: env1);
      expect(dec1, 'Msg 1 from Bob');

      // Message 2 from Bob
      final env2 = await bobEngine.encryptPayload(conversationId: convId, plaintext: 'Msg 2 from Bob');
      final dec2 = await aliceEngine.decryptPayload(conversationId: convId, envelopeRaw: env2);
      expect(dec2, 'Msg 2 from Bob');

      // Message 3 from Bob
      final env3 = await bobEngine.encryptPayload(conversationId: convId, plaintext: 'Msg 3 from Bob');
      final dec3 = await aliceEngine.decryptPayload(conversationId: convId, envelopeRaw: env3);
      expect(dec3, 'Msg 3 from Bob');
    });

    test('Tampered ciphertext envelope is rejected by AES-256-GCM authentication tag', () async {
      const convId = 'conv-tamper-test';

      final aliceBundleRaw = await aliceEngine.exportPublishableBundle();
      final aliceDeviceBundle = DeviceKeyBundleModel(
        deviceId: 'alice-device-1',
        identityKey: aliceBundleRaw['identityKey'] as String,
        signedPrekeyId: aliceBundleRaw['signedPrekeyId'] as int,
        signedPrekey: aliceBundleRaw['signedPrekey'] as String,
        signedPrekeySignature: aliceBundleRaw['signedPrekeySignature'] as String,
      );

      await bobEngine.initiateOutboundSession(
        conversationId: convId,
        recipientBundle: aliceDeviceBundle,
      );

      final legitimateEnvelopeRaw = await bobEngine.encryptPayload(
        conversationId: convId,
        plaintext: 'Authenticate me strictly',
      );

      final envelopeMap = jsonDecode(legitimateEnvelopeRaw) as Map<String, dynamic>;
      // Tamper with ciphertext by flipping bits
      final originalCipher = base64Decode(envelopeMap['ciphertext'] as String);
      originalCipher[0] ^= 0xFF; // Bit flip
      envelopeMap['ciphertext'] = base64Encode(originalCipher);
      final tamperedEnvelopeRaw = jsonEncode(envelopeMap);

      // Alice attempts to decrypt tampered envelope -> should fail verification
      expect(
        () => aliceEngine.decryptPayload(conversationId: convId, envelopeRaw: tamperedEnvelopeRaw),
        throwsA(anything),
      );
    });

    test('Invalid Signed Pre-key signature halts session initiation', () async {
      const convId = 'conv-mitm-test';

      final aliceBundleRaw = await aliceEngine.exportPublishableBundle();

      // Corrupt SPK signature (simulating MitM attacker altering Alice's public key)
      final corruptedBundle = DeviceKeyBundleModel(
        deviceId: 'alice-device-1',
        identityKey: aliceBundleRaw['identityKey'] as String,
        signedPrekeyId: aliceBundleRaw['signedPrekeyId'] as int,
        signedPrekey: aliceBundleRaw['signedPrekey'] as String,
        signedPrekeySignature: base64Encode(List.filled(64, 0)), // Fake zero signature
      );

      expect(
        () => bobEngine.initiateOutboundSession(
          conversationId: convId,
          recipientBundle: corruptedBundle,
        ),
        throwsA(isA<StateError>()),
      );
    });
  });
}
