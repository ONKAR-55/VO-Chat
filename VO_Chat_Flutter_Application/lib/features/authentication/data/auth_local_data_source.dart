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
    _deviceIdentifier ??= 'device_${DateTime.now().millisecondsSinceEpoch}';
    return _deviceIdentifier!;
  }

  @override
  Future<void> clearAuthData() async {
    _tokens = null;
    _user = null;
  }
}
