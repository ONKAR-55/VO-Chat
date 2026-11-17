import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

abstract class E2eeKeyStore {
  Future<void> init();
  Future<bool> hasIdentityKeys();
  Future<void> saveIdentityKeys({
    required List<int> ed25519Private,
    required List<int> ed25519Public,
    required List<int> x25519Private,
    required List<int> x25519Public,
  });
  Future<List<int>?> getIdentityEd25519Private();
  Future<List<int>?> getIdentityEd25519Public();
  Future<List<int>?> getIdentityX25519Private();
  Future<List<int>?> getIdentityX25519Public();

  Future<void> saveSignedPrekey({
    required int keyId,
    required List<int> privateKey,
    required List<int> publicKey,
    required List<int> signature,
  });
  Future<int?> getSignedPrekeyId();
  Future<List<int>?> getSignedPrekeyPrivate();
  Future<List<int>?> getSignedPrekeyPublic();
  Future<List<int>?> getSignedPrekeySignature();

  Future<void> saveOneTimePrekeys(Map<int, Map<String, List<int>>> keys);
  Future<Map<int, List<int>>> getOneTimePrekeyPublicMap();
  Future<List<int>?> consumeOneTimePrekeyPrivate(int keyId);

  Future<void> saveSession(String conversationId, Map<String, dynamic> sessionState);
  Future<Map<String, dynamic>?> getSession(String conversationId);
  Future<void> removeSession(String conversationId);
}

class SecureE2eeKeyStore implements E2eeKeyStore {
  final FlutterSecureStorage secureStorage;
  final Map<String, String> _memoryCache = {};
  bool _useMemoryFallback = false;

  SecureE2eeKeyStore({FlutterSecureStorage? storage})
      : secureStorage = storage ?? const FlutterSecureStorage();

  @override
  Future<void> init() async {
    try {
      await secureStorage.write(key: '__test_probe__', value: 'probe');
      await secureStorage.delete(key: '__test_probe__');
    } catch (_) {
      _useMemoryFallback = true;
    }
  }

  Future<void> _write(String key, String value) async {
    _memoryCache[key] = value;
    if (!_useMemoryFallback) {
      try {
        await secureStorage.write(key: key, value: value);
      } catch (_) {
        _useMemoryFallback = true;
      }
    }
  }

  Future<String?> _read(String key) async {
    if (_memoryCache.containsKey(key)) return _memoryCache[key];
    if (!_useMemoryFallback) {
      try {
        final val = await secureStorage.read(key: key);
        if (val != null) _memoryCache[key] = val;
        return val;
      } catch (_) {
        _useMemoryFallback = true;
      }
    }
    return _memoryCache[key];
  }

  Future<void> _delete(String key) async {
    _memoryCache.remove(key);
    if (!_useMemoryFallback) {
      try {
        await secureStorage.delete(key: key);
      } catch (_) {}
    }
  }

  @override
  Future<bool> hasIdentityKeys() async {
    final pub = await _read('vo_e2ee_ik_ed25519_pub');
    return pub != null && pub.isNotEmpty;
  }

  @override
  Future<void> saveIdentityKeys({
    required List<int> ed25519Private,
    required List<int> ed25519Public,
    required List<int> x25519Private,
    required List<int> x25519Public,
  }) async {
    await _write('vo_e2ee_ik_ed25519_priv', base64Encode(ed25519Private));
    await _write('vo_e2ee_ik_ed25519_pub', base64Encode(ed25519Public));
    await _write('vo_e2ee_ik_x25519_priv', base64Encode(x25519Private));
    await _write('vo_e2ee_ik_x25519_pub', base64Encode(x25519Public));
  }

  @override
  Future<List<int>?> getIdentityEd25519Private() async {
    final val = await _read('vo_e2ee_ik_ed25519_priv');
    return val != null ? base64Decode(val) : null;
  }

  @override
  Future<List<int>?> getIdentityEd25519Public() async {
    final val = await _read('vo_e2ee_ik_ed25519_pub');
    return val != null ? base64Decode(val) : null;
  }

  @override
  Future<List<int>?> getIdentityX25519Private() async {
    final val = await _read('vo_e2ee_ik_x25519_priv');
    return val != null ? base64Decode(val) : null;
  }

  @override
  Future<List<int>?> getIdentityX25519Public() async {
    final val = await _read('vo_e2ee_ik_x25519_pub');
    return val != null ? base64Decode(val) : null;
  }

  @override
  Future<void> saveSignedPrekey({
    required int keyId,
    required List<int> privateKey,
    required List<int> publicKey,
    required List<int> signature,
  }) async {
    await _write('vo_e2ee_spk_id', keyId.toString());
    await _write('vo_e2ee_spk_priv', base64Encode(privateKey));
    await _write('vo_e2ee_spk_pub', base64Encode(publicKey));
    await _write('vo_e2ee_spk_sig', base64Encode(signature));
  }

  @override
  Future<int?> getSignedPrekeyId() async {
    final val = await _read('vo_e2ee_spk_id');
    return val != null ? int.tryParse(val) : null;
  }

  @override
  Future<List<int>?> getSignedPrekeyPrivate() async {
    final val = await _read('vo_e2ee_spk_priv');
    return val != null ? base64Decode(val) : null;
  }

  @override
  Future<List<int>?> getSignedPrekeyPublic() async {
    final val = await _read('vo_e2ee_spk_pub');
    return val != null ? base64Decode(val) : null;
  }

  @override
  Future<List<int>?> getSignedPrekeySignature() async {
    final val = await _read('vo_e2ee_spk_sig');
    return val != null ? base64Decode(val) : null;
  }

  @override
  Future<void> saveOneTimePrekeys(Map<int, Map<String, List<int>>> keys) async {
    final existingJson = await _read('vo_e2ee_otpks');
    final Map<String, dynamic> map = existingJson != null ? jsonDecode(existingJson) : {};

    for (final entry in keys.entries) {
      map[entry.key.toString()] = {
        'priv': base64Encode(entry.value['priv']!),
        'pub': base64Encode(entry.value['pub']!),
      };
    }
    await _write('vo_e2ee_otpks', jsonEncode(map));
  }

  @override
  Future<Map<int, List<int>>> getOneTimePrekeyPublicMap() async {
    final existingJson = await _read('vo_e2ee_otpks');
    if (existingJson == null) return {};

    final Map<String, dynamic> map = jsonDecode(existingJson);
    final result = <int, List<int>>{};
    for (final entry in map.entries) {
      final keyId = int.tryParse(entry.key);
      if (keyId != null && entry.value is Map && entry.value['pub'] != null) {
        result[keyId] = base64Decode(entry.value['pub'] as String);
      }
    }
    return result;
  }

  @override
  Future<List<int>?> consumeOneTimePrekeyPrivate(int keyId) async {
    final existingJson = await _read('vo_e2ee_otpks');
    if (existingJson == null) return null;

    final Map<String, dynamic> map = jsonDecode(existingJson);
    final keyStr = keyId.toString();
    if (!map.containsKey(keyStr)) return null;

    final entry = map[keyStr] as Map<String, dynamic>;
    final privBase64 = entry['priv'] as String;

    // Delete consumed OTPK from device for forward secrecy
    map.remove(keyStr);
    await _write('vo_e2ee_otpks', jsonEncode(map));

    return base64Decode(privBase64);
  }

  @override
  Future<void> saveSession(String conversationId, Map<String, dynamic> sessionState) async {
    await _write('vo_e2ee_sess_$conversationId', jsonEncode(sessionState));
  }

  @override
  Future<Map<String, dynamic>?> getSession(String conversationId) async {
    final val = await _read('vo_e2ee_sess_$conversationId');
    return val != null ? jsonDecode(val) as Map<String, dynamic> : null;
  }

  @override
  Future<void> removeSession(String conversationId) async {
    await _delete('vo_e2ee_sess_$conversationId');
  }
}
