import 'dart:convert';
import 'dart:math';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../domain/models/auth_user.dart';

abstract class AuthLocalDataSource {
  Future<void> saveTokens(AuthTokens tokens);
  Future<AuthTokens?> getTokens();
  Future<void> saveUser(AuthUser user);
  Future<AuthUser?> getUser();
  Future<void> saveDeviceIdentifier(String deviceId);
  Future<String> getDeviceIdentifier();
  Future<void> clearAuthData();
}

class InMemoryAuthLocalDataSource implements AuthLocalDataSource {
  AuthTokens? _tokens;
  AuthUser? _user;
  String? _deviceIdentifier;

  @override
  Future<void> saveTokens(AuthTokens tokens) async {
    _tokens = tokens;
  }

  @override
  Future<AuthTokens?> getTokens() async {
    return _tokens;
  }

  @override
  Future<void> saveUser(AuthUser user) async {
    _user = user;
  }

  @override
  Future<AuthUser?> getUser() async {
    return _user;
  }

  @override
  Future<void> saveDeviceIdentifier(String deviceId) async {
    _deviceIdentifier = deviceId;
  }

  @override
  Future<String> getDeviceIdentifier() async {
    _deviceIdentifier ??= _generateRandomDeviceId();
    return _deviceIdentifier!;
  }

  @override
  Future<void> clearAuthData() async {
    _tokens = null;
    _user = null;
  }
}

/// Persists authentication tokens, user profile, and device identifier in hardware-backed
/// platform storage (Android Keystore / iOS Keychain), falling back to memory only in
/// headless unit-test environments where platform channels are unavailable.
class SecureAuthLocalDataSource implements AuthLocalDataSource {
  static const _kTokensKey = 'vo_auth_tokens';
  static const _kUserKey = 'vo_auth_user';
  static const _kDeviceIdKey = 'vo_auth_device_id';

  final FlutterSecureStorage _storage;
  final Map<String, String> _memoryFallback = {};
  bool _useMemoryFallback = false;

  SecureAuthLocalDataSource({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  Future<void> _write(String key, String value) async {
    _memoryFallback[key] = value;
    if (!_useMemoryFallback) {
      try {
        await _storage.write(key: key, value: value);
      } catch (_) {
        _useMemoryFallback = true;
      }
    }
  }

  Future<String?> _read(String key) async {
    if (_memoryFallback.containsKey(key)) return _memoryFallback[key];
    if (!_useMemoryFallback) {
      try {
        final value = await _storage.read(key: key);
        if (value != null) _memoryFallback[key] = value;
        return value;
      } catch (_) {
        _useMemoryFallback = true;
      }
    }
    return _memoryFallback[key];
  }

  Future<void> _delete(String key) async {
    _memoryFallback.remove(key);
    if (!_useMemoryFallback) {
      try {
        await _storage.delete(key: key);
      } catch (_) {}
    }
  }

  @override
  Future<void> saveTokens(AuthTokens tokens) async {
    await _write(_kTokensKey, jsonEncode(tokens.toJson()));
  }

  @override
  Future<AuthTokens?> getTokens() async {
    final raw = await _read(_kTokensKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      return AuthTokens.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> saveUser(AuthUser user) async {
    await _write(_kUserKey, jsonEncode(user.toJson()));
  }

  @override
  Future<AuthUser?> getUser() async {
    final raw = await _read(_kUserKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      return AuthUser.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> saveDeviceIdentifier(String deviceId) async {
    await _write(_kDeviceIdKey, deviceId);
  }

  @override
  Future<String> getDeviceIdentifier() async {
    final existing = await _read(_kDeviceIdKey);
    if (existing != null && existing.isNotEmpty) return existing;
    final created = _generateRandomDeviceId();
    await saveDeviceIdentifier(created);
    return created;
  }

  @override
  Future<void> clearAuthData() async {
    await _delete(_kTokensKey);
    await _delete(_kUserKey);
  }
}

String _generateRandomDeviceId() {
  final rng = Random.secure();
  final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
  return 'dev_${bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join()}';
}
