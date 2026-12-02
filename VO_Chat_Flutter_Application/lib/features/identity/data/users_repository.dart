import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';

abstract class UsersRepository {
  Future<void> blockUser(String userId);
  Future<void> unblockUser(String userId);
  Future<List<Map<String, dynamic>>> getBlockedUsers();
  Future<void> updateProfile({String? displayName});
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  });
  Future<void> changePhone({
    required String newPhoneNumber,
    required String supabaseToken,
  });
}

class UsersRepositoryImpl implements UsersRepository {
  final ApiClient apiClient;

  UsersRepositoryImpl(this.apiClient);

  @override
  Future<void> blockUser(String userId) async {
    await apiClient.post(
      '${ApiEndpoints.users}/block',
      body: {'blockedId': userId},
    );
  }

  @override
  Future<void> unblockUser(String userId) async {
    await apiClient.post(
      '${ApiEndpoints.users}/unblock',
      body: {'blockedId': userId},
    );
  }

  @override
  Future<List<Map<String, dynamic>>> getBlockedUsers() async {
    final response = await apiClient.get('${ApiEndpoints.users}/blocked');
    final list = response['data'] as List<dynamic>? ?? [];
    return list.cast<Map<String, dynamic>>();
  }

  @override
  Future<void> updateProfile({String? displayName}) async {
    await apiClient.patch(
      '${ApiEndpoints.users}/me',
      body: {'displayName': displayName},
    );
  }

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    await apiClient.post(
      '${ApiEndpoints.users}/change-password',
      body: {
        'currentPassword': currentPassword,
        'newPassword': newPassword,
      },
    );
  }

  @override
  Future<void> changePhone({
    required String newPhoneNumber,
    required String supabaseToken,
  }) async {
    await apiClient.post(
      '${ApiEndpoints.users}/change-phone',
      body: {
        'newPhoneNumber': newPhoneNumber,
        'supabaseToken': supabaseToken,
      },
    );
  }
}
