import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:cryptography/cryptography.dart';

void main() {
  group('Cryptographic Primitives Evaluation', () {
    test('Ed25519 sign and verify key signatures', () async {
      final ed25519 = Ed25519();
      final keyPair = await ed25519.newKeyPair();
      final message = utf8.encode('Signed Prekey Test Payload');

      final signature = await ed25519.sign(message, keyPair: keyPair);

      final isValid = await ed25519.verify(message, signature: signature);
      expect(isValid, isTrue);

      // Verify tampered message fails
      final isTamperedValid = await ed25519.verify(utf8.encode('Tampered Payload'), signature: signature);
      expect(isTamperedValid, isFalse);
    });

    test('X25519 Diffie-Hellman key agreement agreement between Alice and Bob', () async {
      final x25519 = X25519();

      final aliceKeyPair = await x25519.newKeyPair();
      final alicePublic = await aliceKeyPair.extractPublicKey();

      final bobKeyPair = await x25519.newKeyPair();
      final bobPublic = await bobKeyPair.extractPublicKey();

      final aliceShared = await x25519.sharedSecretKey(
        keyPair: aliceKeyPair,
        remotePublicKey: bobPublic,
      );

      final bobShared = await x25519.sharedSecretKey(
        keyPair: bobKeyPair,
        remotePublicKey: alicePublic,
      );

      final aliceBytes = await aliceShared.extractBytes();
      final bobBytes = await bobShared.extractBytes();

      expect(aliceBytes, equals(bobBytes));
    });

    test('AES-256-GCM authenticated encryption and decryption', () async {
      final algorithm = AesGcm.with256bits();
      final secretKey = await algorithm.newSecretKey();
      final plaintext = utf8.encode('Top Secret VO Chat Plaintext');

      final secretBox = await algorithm.encrypt(plaintext, secretKey: secretKey);

      final decrypted = await algorithm.decrypt(secretBox, secretKey: secretKey);
      expect(utf8.decode(decrypted), equals('Top Secret VO Chat Plaintext'));
    });
  });
}
