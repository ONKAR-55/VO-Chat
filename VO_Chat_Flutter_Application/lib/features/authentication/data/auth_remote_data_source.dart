import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../domain/models/auth_user.dart';

abstract class AuthRemoteDataSource {
  Future<Map<String, dynamic>> register({
    required String phoneNumber,
    required String password,
    String? displayName,
    required Map<String, dynamic> device,
    String? supabaseToken,
  });

  Future<Map<String, dynamic>> login({
    required String phoneNumber,
    required String password,
    required Map<String, dynamic> device,
  });

  Future<AuthTokens> refresh(String refreshToken);
  Future<void> logout();
  Future<void> revokeAll();
}

class AuthRemoteDataSourceImpl implements AuthRemoteDataSource {
  final ApiClient _client;

  AuthRemoteDataSourceImpl(this._client);

  @override
  Future<Map<String, dynamic>> register({
    required String phoneNumber,
    required String password,
    String? displayName,
    required Map<String, dynamic> device,
    String? supabaseToken,
  }) async {
    final body = <String, dynamic>{
      'phoneNumber': phoneNumber,
      'password': password,
      'device': device,
      'supabaseToken': supabaseToken ?? 'mock-supabase-token-verified',
    };
    if (displayName != null) {
      body['displayName'] = displayName;
    }

    final response = await _client.post(
      ApiEndpoints.authRegister,
      body: body,
    );

    return response['data'] as Map<String, dynamic>;
  }

  @override
  Future<Map<String, dynamic>> login({
    required String phoneNumber,
    required String password,
    required Map<String, dynamic> device,
  }) async {
    final response = await _client.post(
      ApiEndpoints.authLogin,
      body: {
        'phoneNumber': phoneNumber,
        'password': password,
        'device': device,
      },
    );

    return response['data'] as Map<String, dynamic>;
  }

  @override
  Future<AuthTokens> refresh(String refreshToken) async {
    final response = await _client.post(
      ApiEndpoints.authRefresh,
      body: {'refreshToken': refreshToken},
    );

    final data = response['data'] as Map<String, dynamic>;
    return AuthTokens.fromJson(data);
  }

  @override
  Future<void> logout() async {
    await _client.post(ApiEndpoints.authLogout);
  }

  @override
  Future<void> revokeAll() async {
    await _client.post('/auth/revoke-all');
  }
}
