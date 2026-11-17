import '../../../core/crypto/e2ee_models.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';

abstract class KeyBundlesRemoteDataSource {
  Future<void> publishBundle(Map<String, dynamic> bundle);
  Future<List<DeviceKeyBundleModel>> getPrekeyBundles(String userId);
  Future<int> replenishOneTimePrekeys(List<Map<String, dynamic>> keys);
  Future<int> getUnconsumedPrekeyCount();
}

class KeyBundlesRemoteDataSourceImpl implements KeyBundlesRemoteDataSource {
  final ApiClient apiClient;

  KeyBundlesRemoteDataSourceImpl(this.apiClient);

  @override
  Future<void> publishBundle(Map<String, dynamic> bundle) async {
    await apiClient.post(
      ApiEndpoints.keyBundles,
      body: bundle,
    );
  }

  @override
  Future<List<DeviceKeyBundleModel>> getPrekeyBundles(String userId) async {
    final response = await apiClient.get('${ApiEndpoints.keyBundles}/$userId');
    final list = response['data'] as List<dynamic>;
    return list.map((item) => DeviceKeyBundleModel.fromJson(item as Map<String, dynamic>)).toList();
  }

  @override
  Future<int> replenishOneTimePrekeys(List<Map<String, dynamic>> keys) async {
    final response = await apiClient.post(
      '${ApiEndpoints.keyBundles}/replenish',
      body: {'oneTimePrekeys': keys},
    );
    return (response['remainingUnconsumedCount'] as num?)?.toInt() ?? 0;
  }

  @override
  Future<int> getUnconsumedPrekeyCount() async {
    final response = await apiClient.get('${ApiEndpoints.keyBundles}/count');
    final data = response['data'] as Map<String, dynamic>;
    return (data['unconsumedCount'] as num?)?.toInt() ?? 0;
  }
}
