import 'dart:convert';
import 'package:cryptography/cryptography.dart';
import 'e2ee_key_store.dart';
import 'e2ee_models.dart';

class E2eeEngine {
  final E2eeKeyStore keyStore;

  final Ed25519 _ed25519 = Ed25519();
  final X25519 _x25519 = X25519();
  final AesGcm _aesGcm = AesGcm.with256bits();

  E2eeEngine({required this.keyStore});

  Future<void> initializeKeysIfNeeded() async {
    final hasKeys = await keyStore.hasIdentityKeys();
    if (!hasKeys) {
      await generateAndSaveInitialKeys();
    }
  }

  Future<void> generateAndSaveInitialKeys({int oneTimeKeyCount = 25}) async {
    // 1. Identity Key Pairs (Ed25519 for signatures, X25519 for DH)
    final edPair = await _ed25519.newKeyPair();
    final edPriv = await edPair.extractPrivateKeyBytes();
    final edPub = (await edPair.extractPublicKey()).bytes;

    final xPair = await _x25519.newKeyPair();
    final xPriv = await xPair.extractPrivateKeyBytes();
    final xPub = (await xPair.extractPublicKey()).bytes;

    await keyStore.saveIdentityKeys(
      ed25519Private: edPriv,
      ed25519Public: edPub,
      x25519Private: xPriv,
      x25519Public: xPub,
    );

    // 2. Signed Pre-Key Pair
    final spkPair = await _x25519.newKeyPair();
    final spkPriv = await spkPair.extractPrivateKeyBytes();
    final spkPub = (await spkPair.extractPublicKey()).bytes;

    final signature = await _ed25519.sign(spkPub, keyPair: edPair);

    await keyStore.saveSignedPrekey(
      keyId: 1,
      privateKey: spkPriv,
      publicKey: spkPub,
      signature: signature.bytes,
    );

    // 3. One-Time Pre-Key Pairs
    final otpkMap = <int, Map<String, List<int>>>{};
    for (int i = 1; i <= oneTimeKeyCount; i++) {
      final pair = await _x25519.newKeyPair();
      final priv = await pair.extractPrivateKeyBytes();
      final pub = (await pair.extractPublicKey()).bytes;
      otpkMap[i] = {'priv': priv, 'pub': pub};
    }
    await keyStore.saveOneTimePrekeys(otpkMap);
  }

  Future<Map<String, dynamic>> exportPublishableBundle() async {
    final edPub = await keyStore.getIdentityEd25519Public();
    final spkId = await keyStore.getSignedPrekeyId();
    final spkPub = await keyStore.getSignedPrekeyPublic();
    final spkSig = await keyStore.getSignedPrekeySignature();
    final otpkPubMap = await keyStore.getOneTimePrekeyPublicMap();

    if (edPub == null || spkId == null || spkPub == null || spkSig == null) {
      throw StateError('Cannot export bundle: local E2EE keys not generated yet');
    }

    final oneTimeKeysList = otpkPubMap.entries.map((e) => {
      'keyId': e.key,
      'publicKey': base64Encode(e.value),
    }).toList();

    return {
      'identityKey': base64Encode(edPub),
      'signedPrekeyId': spkId,
      'signedPrekey': base64Encode(spkPub),
      'signedPrekeySignature': base64Encode(spkSig),
      'oneTimePrekeys': oneTimeKeysList,
    };
  }

  Future<void> initiateOutboundSession({
    required String conversationId,
    required DeviceKeyBundleModel recipientBundle,
  }) async {
    // 1. Verify Recipient Signed Prekey Signature with Recipient Ed25519 Identity Key
    final recipientEdPubBytes = base64Decode(recipientBundle.identityKey);
    final recipientSpkPubBytes = base64Decode(recipientBundle.signedPrekey);
    final recipientSpkSigBytes = base64Decode(recipientBundle.signedPrekeySignature);

    final signature = Signature(
      recipientSpkSigBytes,
      publicKey: SimplePublicKey(recipientEdPubBytes, type: KeyPairType.ed25519),
    );

    final isValid = await _ed25519.verify(recipientSpkPubBytes, signature: signature);
    if (!isValid) {
      throw StateError('E2EE Security Alert: Invalid Signed Pre-Key signature from recipient device');
    }

    // 2. Local Identity & Ephemeral Keys
    final myXPriv = await keyStore.getIdentityX25519Private();
    if (myXPriv == null) throw StateError('Local X25519 identity key missing');

    final myEphemeralKeyPair = await _x25519.newKeyPair();
    final myEphemeralPub = await myEphemeralKeyPair.extractPublicKey();

    final recipientSpkPublicKey = SimplePublicKey(recipientSpkPubBytes, type: KeyPairType.x25519);

    // 3. Perform Diffie-Hellman Key Exchanges
    final dh1 = await _x25519.sharedSecretKey(keyPair: myEphemeralKeyPair, remotePublicKey: recipientSpkPublicKey);

    final dhBytes = <int>[];
    dhBytes.addAll(await dh1.extractBytes());

    int? usedOtpkId;
    if (recipientBundle.oneTimePrekey != null) {
      usedOtpkId = recipientBundle.oneTimePrekey!.keyId;
      final otpkPub = SimplePublicKey(base64Decode(recipientBundle.oneTimePrekey!.publicKey), type: KeyPairType.x25519);
      final dh2 = await _x25519.sharedSecretKey(keyPair: myEphemeralKeyPair, remotePublicKey: otpkPub);
      dhBytes.addAll(await dh2.extractBytes());
    }

    // 4. Derive Master Key using HKDF
    final hkdf = Hkdf(hmac: Hmac.sha256(), outputLength: 32);
    final derivedSecret = await hkdf.deriveKey(
      secretKey: SecretKey(dhBytes),
      info: utf8.encode('VO_Chat_X3DH_v1'),
    );
    final masterKeyBytes = await derivedSecret.extractBytes();

    // 5. Save Outbound Session
    final sessionState = {
      'conversationId': conversationId,
      'isInitiator': true,
      'masterKey': base64Encode(masterKeyBytes),
      'ephemeralKey': base64Encode(myEphemeralPub.bytes),
      'oneTimeKeyId': usedOtpkId,
      'senderCounter': 0,
      'receiverCounter': 0,
    };

    await keyStore.saveSession(conversationId, sessionState);
  }

  Future<void> _initiateInboundSessionFromEnvelope({
    required String conversationId,
    required EncryptedEnvelope envelope,
  }) async {
    if (envelope.ephemeralKey == null) {
      throw StateError('Cannot establish inbound E2EE session: missing ephemeral public key');
    }

    final senderEphemeralPubBytes = base64Decode(envelope.ephemeralKey!);
    final senderEphemeralPub = SimplePublicKey(senderEphemeralPubBytes, type: KeyPairType.x25519);

    final mySpkPriv = await keyStore.getSignedPrekeyPrivate();
    if (mySpkPriv == null) throw StateError('Local signed prekey private key missing');
    final mySpkKeyPair = await _x25519.newKeyPairFromSeed(mySpkPriv);

    final dhBytes = <int>[];

    // DH1 mirror: DH(mySpk, senderEphemeral)
    final dh1 = await _x25519.sharedSecretKey(keyPair: mySpkKeyPair, remotePublicKey: senderEphemeralPub);
    dhBytes.addAll(await dh1.extractBytes());

    if (envelope.oneTimeKeyId != null) {
      final otpkPriv = await keyStore.consumeOneTimePrekeyPrivate(envelope.oneTimeKeyId!);
      if (otpkPriv != null) {
        final myOtpkKeyPair = await _x25519.newKeyPairFromSeed(otpkPriv);
        final dh2 = await _x25519.sharedSecretKey(keyPair: myOtpkKeyPair, remotePublicKey: senderEphemeralPub);
        dhBytes.addAll(await dh2.extractBytes());
      }
    }

    final hkdf = Hkdf(hmac: Hmac.sha256(), outputLength: 32);
    final derivedSecret = await hkdf.deriveKey(
      secretKey: SecretKey(dhBytes),
      info: utf8.encode('VO_Chat_X3DH_v1'),
    );
    final masterKeyBytes = await derivedSecret.extractBytes();

    final sessionState = {
      'conversationId': conversationId,
      'isInitiator': false,
      'masterKey': base64Encode(masterKeyBytes),
      'senderCounter': 0,
      'receiverCounter': 0,
    };

    await keyStore.saveSession(conversationId, sessionState);
  }

  Future<String> encryptPayload({
    required String conversationId,
    required String plaintext,
  }) async {
    final session = await keyStore.getSession(conversationId);
    if (session == null) {
      throw StateError('No E2EE session found for conversation $conversationId');
    }

    final masterKeyBytes = base64Decode(session['masterKey'] as String);
    final counter = (session['senderCounter'] as num).toInt();

    // Derive message encryption key using HKDF per counter (ratchet step)
    final hkdf = Hkdf(hmac: Hmac.sha256(), outputLength: 32);
    final msgKey = await hkdf.deriveKey(
      secretKey: SecretKey(masterKeyBytes),
      info: utf8.encode('msg_key_$counter'),
    );

    final plaintextBytes = utf8.encode(plaintext);
    final secretBox = await _aesGcm.encrypt(
      plaintextBytes,
      secretKey: msgKey,
      aad: utf8.encode('conv:$conversationId:counter:$counter'),
    );

    // Update sender counter
    session['senderCounter'] = counter + 1;
    await keyStore.saveSession(conversationId, session);

    final envelope = EncryptedEnvelope(
      version: 1,
      ephemeralKey: session['ephemeralKey'] as String?,
      oneTimeKeyId: session['oneTimeKeyId'] as int?,
      counter: counter,
      ciphertext: base64Encode(secretBox.cipherText),
      nonce: base64Encode(secretBox.nonce),
      mac: base64Encode(secretBox.mac.bytes),
    );

    return envelope.serialize();
  }

  Future<String> decryptPayload({
    required String conversationId,
    required String envelopeRaw,
  }) async {
    final envelope = EncryptedEnvelope.tryDeserialize(envelopeRaw);
    if (envelope == null) {
      // If message is not an encrypted envelope (e.g. legacy plain text), return as-is
      return envelopeRaw;
    }

    var session = await keyStore.getSession(conversationId);
    if (session == null) {
      // Inbound session initialization
      await _initiateInboundSessionFromEnvelope(
        conversationId: conversationId,
        envelope: envelope,
      );
      session = await keyStore.getSession(conversationId);
    }

    if (session == null) {
      throw StateError('Failed to establish session for message decryption');
    }

    final masterKeyBytes = base64Decode(session['masterKey'] as String);
    final counter = envelope.counter;

    // Derive message encryption key matching counter
    final hkdf = Hkdf(hmac: Hmac.sha256(), outputLength: 32);
    final msgKey = await hkdf.deriveKey(
      secretKey: SecretKey(masterKeyBytes),
      info: utf8.encode('msg_key_$counter'),
    );

    final cipherTextBytes = base64Decode(envelope.ciphertext);
    final nonceBytes = base64Decode(envelope.nonce);
    final macBytes = base64Decode(envelope.mac);

    final secretBox = SecretBox(
      cipherTextBytes,
      nonce: nonceBytes,
      mac: Mac(macBytes),
    );

    final decryptedBytes = await _aesGcm.decrypt(
      secretBox,
      secretKey: msgKey,
      aad: utf8.encode('conv:$conversationId:counter:$counter'),
    );

    // Update receiver counter
    session['receiverCounter'] = counter + 1;
    await keyStore.saveSession(conversationId, session);

    return utf8.decode(decryptedBytes);
  }
}
