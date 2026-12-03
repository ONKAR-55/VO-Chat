import '../models/auth_user.dart';

abstract class AuthRepository {
  Future<AuthUser?> getCurrentUser();
  Future<bool> isAuthenticated();
  Future<bool> checkPhoneExists(String phoneNumber);
  Future<void> sendOtp(String phoneNumber);
  Future<String> verifyOtp({
    required String phoneNumber,
    required String otpCode,
  });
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
