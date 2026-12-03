import '../../../core/network/api_client.dart';
import '../../../core/platform/platform_info.dart';
import '../domain/models/auth_user.dart';
import '../domain/repositories/auth_repository.dart';
import 'auth_local_data_source.dart';
import 'auth_remote_data_source.dart';

class AuthRepositoryImpl implements AuthRepository {
  final AuthRemoteDataSource remoteDataSource;
  final AuthLocalDataSource localDataSource;
  final ApiClient apiClient;
  final PlatformInfo platformInfo;

  AuthRepositoryImpl({
    required this.remoteDataSource,
    required this.localDataSource,
    required this.apiClient,
    required this.platformInfo,
  });

  @override
  Future<AuthUser?> getCurrentUser() async {
    return localDataSource.getUser();
  }

  @override
  Future<bool> isAuthenticated() async {
    final tokens = await localDataSource.getTokens();
    if (tokens != null) {
      apiClient.setAuthToken(tokens.accessToken);
      return true;
    }
    return false;
  }

  @override
  Future<bool> checkPhoneExists(String phoneNumber) async {
    return remoteDataSource.checkPhoneExists(phoneNumber);
  }

  @override
  Future<void> sendOtp(String phoneNumber) async {
    await remoteDataSource.sendOtp(phoneNumber);
  }

  @override
  Future<String> verifyOtp({
    required String phoneNumber,
    required String otpCode,
  }) async {
    return remoteDataSource.verifyOtp(
      phoneNumber: phoneNumber,
      otpCode: otpCode,
    );
  }

  @override
  Future<AuthUser> register({
    required String phoneNumber,
    required String password,
    String? displayName,
    String? supabaseToken,
  }) async {
    final deviceId = await localDataSource.getDeviceIdentifier();
    final deviceData = {
      'identifier': deviceId,
      'name': '${platformInfo.platformName} Device',
      'platform': platformInfo.isAndroid
          ? 'android'
          : platformInfo.isIOS
              ? 'ios'
              : 'other',
    };

    final result = await remoteDataSource.register(
      phoneNumber: phoneNumber,
      password: password,
      displayName: displayName,
      device: deviceData,
      supabaseToken: supabaseToken,
    );

    final user = AuthUser.fromJson(result['user'] as Map<String, dynamic>);
    final tokens = AuthTokens.fromJson(result['tokens'] as Map<String, dynamic>);

    await localDataSource.saveUser(user);
    await localDataSource.saveTokens(tokens);
    apiClient.setAuthToken(tokens.accessToken);

    return user;
  }

  @override
  Future<AuthUser> login({
    required String phoneNumber,
    required String password,
  }) async {
    final deviceId = await localDataSource.getDeviceIdentifier();
    final deviceData = {
      'identifier': deviceId,
      'name': '${platformInfo.platformName} Device',
      'platform': platformInfo.isAndroid
          ? 'android'
          : platformInfo.isIOS
              ? 'ios'
              : 'other',
    };

    final result = await remoteDataSource.login(
      phoneNumber: phoneNumber,
      password: password,
      device: deviceData,
    );

    final user = AuthUser.fromJson(result['user'] as Map<String, dynamic>);
    final tokens = AuthTokens.fromJson(result['tokens'] as Map<String, dynamic>);

    await localDataSource.saveUser(user);
    await localDataSource.saveTokens(tokens);
    apiClient.setAuthToken(tokens.accessToken);

    return user;
  }

  @override
  Future<void> logout() async {
    try {
      await remoteDataSource.logout();
    } catch (_) {
      // Clear local state even if network call fails
    } finally {
      await localDataSource.clearAuthData();
      apiClient.setAuthToken(null);
    }
  }

  @override
  Future<void> revokeAllSessions() async {
    try {
      await remoteDataSource.revokeAll();
    } finally {
      await localDataSource.clearAuthData();
      apiClient.setAuthToken(null);
    }
  }
}
