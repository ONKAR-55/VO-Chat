import 'package:flutter_test/flutter_test.dart';
import 'package:vo_chat/features/authentication/domain/models/auth_user.dart';
import 'package:vo_chat/features/authentication/domain/repositories/auth_repository.dart';
import 'package:vo_chat/features/authentication/presentation/providers/auth_provider.dart';

class MockAuthRepository implements AuthRepository {
  bool authenticated = false;
  AuthUser? user;
  bool shouldFail = false;

  @override
  Future<AuthUser?> getCurrentUser() async => user;

  @override
  Future<bool> isAuthenticated() async => authenticated;

  @override
  Future<bool> checkPhoneExists(String phoneNumber) async => false;

  @override
  Future<void> sendOtp(String phoneNumber) async {}

  @override
  Future<String> verifyOtp({required String phoneNumber, required String otpCode}) async {
    return 'mock-supabase-token-verified';
  }

  @override
  Future<AuthUser> login({required String phoneNumber, required String password}) async {
    if (shouldFail) throw Exception('Invalid credentials');
    authenticated = true;
    user = AuthUser(id: 'user-mock', phoneNumber: phoneNumber, displayName: 'Test');
    return user!;
  }

  @override
  Future<AuthUser> register({
    required String phoneNumber,
    required String password,
    String? displayName,
    String? supabaseToken,
  }) async {
    if (shouldFail) throw Exception('Phone number already exists');
    authenticated = true;
    user = AuthUser(id: 'user-mock-2', phoneNumber: phoneNumber, displayName: displayName);
    return user!;
  }

  @override
  Future<void> logout() async {
    authenticated = false;
    user = null;
  }

  @override
  Future<void> revokeAllSessions() async {
    authenticated = false;
    user = null;
  }
}

void main() {
  late MockAuthRepository repository;
  late AuthProvider provider;

  setUp(() {
    repository = MockAuthRepository();
    provider = AuthProvider(repository);
  });

  group('AuthProvider State Management Tests', () {
    test('initial state is AuthStatus.initial', () {
      expect(provider.status, AuthStatus.initial);
      expect(provider.isAuthenticated, isFalse);
    });

    test('successful login updates status to authenticated', () async {
      final success = await provider.login(phoneNumber: '+1234567890', password: 'password123');

      expect(success, isTrue);
      expect(provider.status, AuthStatus.authenticated);
      expect(provider.currentUser?.phoneNumber, '+1234567890');
      expect(provider.errorMessage, isNull);
    });

    test('failed login sets status to error with message', () async {
      repository.shouldFail = true;
      final success = await provider.login(phoneNumber: '+1234567890', password: 'wrong');

      expect(success, isFalse);
      expect(provider.status, AuthStatus.error);
      expect(provider.errorMessage, contains('Invalid credentials'));
    });

    test('logout transitions back to unauthenticated', () async {
      await provider.login(phoneNumber: '+1234567890', password: 'password123');
      expect(provider.isAuthenticated, isTrue);

      await provider.logout();
      expect(provider.status, AuthStatus.unauthenticated);
      expect(provider.currentUser, isNull);
    });
  });
}
