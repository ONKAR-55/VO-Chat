import 'package:flutter_test/flutter_test.dart';
import 'package:vo_chat/core/network/api_client.dart';
import 'package:vo_chat/core/platform/platform_info.dart';
import 'package:vo_chat/core/config/app_config.dart';
import 'package:vo_chat/features/authentication/data/auth_local_data_source.dart';
import 'package:vo_chat/features/authentication/data/auth_remote_data_source.dart';
import 'package:vo_chat/features/authentication/data/auth_repository_impl.dart';
import 'package:vo_chat/features/authentication/domain/models/auth_user.dart';

class FakeAuthRemoteDataSource implements AuthRemoteDataSource {
  @override
  Future<bool> checkPhoneExists(String phoneNumber) async => false;

  @override
  Future<void> sendOtp(String phoneNumber) async {}

  @override
  Future<String> verifyOtp({required String phoneNumber, required String otpCode}) async {
    return 'mock-supabase-token-verified';
  }

  @override
  Future<Map<String, dynamic>> login({
    required String phoneNumber,
    required String password,
    required Map<String, dynamic> device,
  }) async {
    return {
      'user': {'id': 'user-1', 'phoneNumber': phoneNumber, 'displayName': 'Alice'},
      'tokens': {'accessToken': 'access-token-123', 'refreshToken': 'refresh-token-456', 'expiresIn': 900},
    };
  }

  @override
  Future<Map<String, dynamic>> register({
    required String phoneNumber,
    required String password,
    String? displayName,
    required Map<String, dynamic> device,
    String? supabaseToken,
  }) async {
    return {
      'user': {'id': 'user-2', 'phoneNumber': phoneNumber, 'displayName': displayName},
      'tokens': {'accessToken': 'access-token-789', 'refreshToken': 'refresh-token-012', 'expiresIn': 900},
    };
  }

  @override
  Future<void> logout() async {}

  @override
  Future<AuthTokens> refresh(String refreshToken) async {
    return const AuthTokens(accessToken: 'new-access', refreshToken: 'new-refresh', expiresIn: 900);
  }

  @override
  Future<void> revokeAll() async {}
}

void main() {
  late AuthRepositoryImpl repository;
  late InMemoryAuthLocalDataSource localDataSource;
  late FakeAuthRemoteDataSource remoteDataSource;

  setUp(() {
    localDataSource = InMemoryAuthLocalDataSource();
    remoteDataSource = FakeAuthRemoteDataSource();
    repository = AuthRepositoryImpl(
      remoteDataSource: remoteDataSource,
      localDataSource: localDataSource,
      apiClient: ApiClient(config: AppConfig.fromEnvironment()),
      platformInfo: PlatformInfo(),
    );
  });

  group('AuthRepository Tests', () {
    test('login saves tokens and user data locally', () async {
      final user = await repository.login(phoneNumber: '+1234567890', password: 'password123');

      expect(user.id, 'user-1');
      expect(user.phoneNumber, '+1234567890');

      final isAuth = await repository.isAuthenticated();
      expect(isAuth, isTrue);

      final currentUser = await repository.getCurrentUser();
      expect(currentUser?.displayName, 'Alice');
    });

    test('register saves tokens and authenticates user', () async {
      final user = await repository.register(
        phoneNumber: '+9876543210',
        password: 'password123',
        displayName: 'Bob',
      );

      expect(user.id, 'user-2');
      expect(user.displayName, 'Bob');

      final isAuth = await repository.isAuthenticated();
      expect(isAuth, isTrue);
    });

    test('logout clears local tokens and user', () async {
      await repository.login(phoneNumber: '+1234567890', password: 'password123');
      expect(await repository.isAuthenticated(), isTrue);

      await repository.logout();
      expect(await repository.isAuthenticated(), isFalse);
      expect(await repository.getCurrentUser(), isNull);
    });
  });
}
