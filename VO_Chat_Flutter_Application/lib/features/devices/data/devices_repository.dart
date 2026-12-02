import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../domain/models/device_info.dart';

abstract class DevicesRepository {
  Future<List<DeviceInfo>> getDevices();
  Future<void> revokeDevice(String deviceId);
  Future<void> registerPushToken(String deviceId, String pushToken);
  Future<void> unregisterPushToken(String deviceId);
}

class DevicesRepositoryImpl implements DevicesRepository {
  final ApiClient _client;

  DevicesRepositoryImpl(this._client);

  @override
  Future<List<DeviceInfo>> getDevices() async {
    final response = await _client.get(ApiEndpoints.devices);
    final list = response['data'] as List<dynamic>;
    return list.map((item) => DeviceInfo.fromJson(item as Map<String, dynamic>)).toList();
  }

  @override
  Future<void> revokeDevice(String deviceId) async {
    await _client.post('${ApiEndpoints.devices}/$deviceId');
  }

  @override
  Future<void> registerPushToken(String deviceId, String pushToken) async {
    await _client.put(
      '${ApiEndpoints.devices}/$deviceId/push-token',
      body: {'pushToken': pushToken},
    );
  }

  @override
  Future<void> unregisterPushToken(String deviceId) async {
    await _client.delete('${ApiEndpoints.devices}/$deviceId/push-token');
  }
}
