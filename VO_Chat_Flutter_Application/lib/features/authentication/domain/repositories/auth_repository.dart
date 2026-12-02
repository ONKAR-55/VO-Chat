import '../models/auth_user.dart';

abstract class AuthRepository {
  Future<AuthUser?> getCurrentUser();
  Future<bool> isAuthenticated();
  Future<AuthUser> register({
    required String phoneNumber,
    required String password,
    String? displayName,
    String? supabaseToken,
  });
  Future<AuthUser> login({
    required String phoneNumber,
    required String password,
  });
  Future<void> logout();
  Future<void> revokeAllSessions();
}
