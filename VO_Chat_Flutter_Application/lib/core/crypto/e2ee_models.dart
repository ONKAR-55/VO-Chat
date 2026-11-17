import 'dart:convert';

class OneTimePrekeyModel {
  final int keyId;
  final String publicKey;

  const OneTimePrekeyModel({
    required this.keyId,
    required this.publicKey,
  });

  factory OneTimePrekeyModel.fromJson(Map<String, dynamic> json) {
    return OneTimePrekeyModel(
      keyId: (json['keyId'] as num).toInt(),
      publicKey: json['publicKey'] as String,
    );
  }

  Map<String, dynamic> toJson() => {
    'keyId': keyId,
    'publicKey': publicKey,
  };
}

class DeviceKeyBundleModel {
  final String deviceId;
  final String identityKey;
  final int signedPrekeyId;
  final String signedPrekey;
  final String signedPrekeySignature;
  final OneTimePrekeyModel? oneTimePrekey;

  const DeviceKeyBundleModel({
    required this.deviceId,
    required this.identityKey,
    required this.signedPrekeyId,
    required this.signedPrekey,
    required this.signedPrekeySignature,
    this.oneTimePrekey,
  });

  factory DeviceKeyBundleModel.fromJson(Map<String, dynamic> json) {
    return DeviceKeyBundleModel(
      deviceId: json['deviceId'] as String,
      identityKey: json['identityKey'] as String,
      signedPrekeyId: (json['signedPrekeyId'] as num).toInt(),
      signedPrekey: json['signedPrekey'] as String,
      signedPrekeySignature: json['signedPrekeySignature'] as String,
      oneTimePrekey: json['oneTimePrekey'] != null
          ? OneTimePrekeyModel.fromJson(json['oneTimePrekey'] as Map<String, dynamic>)
          : null,
    );
  }

  Map<String, dynamic> toJson() => {
    'deviceId': deviceId,
    'identityKey': identityKey,
    'signedPrekeyId': signedPrekeyId,
    'signedPrekey': signedPrekey,
    'signedPrekeySignature': signedPrekeySignature,
    if (oneTimePrekey != null) 'oneTimePrekey': oneTimePrekey!.toJson(),
  };
}

class EncryptedEnvelope {
  final int version;
  final String? ephemeralKey;
  final String? ratchetKey;
  final int? oneTimeKeyId;
  final int counter;
  final String ciphertext;
  final String nonce;
  final String mac;

  const EncryptedEnvelope({
    this.version = 1,
    this.ephemeralKey,
    this.ratchetKey,
    this.oneTimeKeyId,
    required this.counter,
    required this.ciphertext,
    required this.nonce,
    required this.mac,
  });

  factory EncryptedEnvelope.fromJson(Map<String, dynamic> json) {
    return EncryptedEnvelope(
      version: (json['version'] as num?)?.toInt() ?? 1,
      ephemeralKey: json['ephemeralKey'] as String?,
      ratchetKey: json['ratchetKey'] as String?,
      oneTimeKeyId: (json['oneTimeKeyId'] as num?)?.toInt(),
      counter: (json['counter'] as num?)?.toInt() ?? 0,
      ciphertext: json['ciphertext'] as String,
      nonce: json['nonce'] as String,
      mac: json['mac'] as String,
    );
  }

  Map<String, dynamic> toJson() => {
    'version': version,
    if (ephemeralKey != null) 'ephemeralKey': ephemeralKey,
    if (ratchetKey != null) 'ratchetKey': ratchetKey,
    if (oneTimeKeyId != null) 'oneTimeKeyId': oneTimeKeyId,
    'counter': counter,
    'ciphertext': ciphertext,
    'nonce': nonce,
    'mac': mac,
  };

  String serialize() => jsonEncode(toJson());

  static EncryptedEnvelope? tryDeserialize(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic> && decoded.containsKey('ciphertext')) {
        return EncryptedEnvelope.fromJson(decoded);
      }
    } catch (_) {}
    return null;
  }
}
