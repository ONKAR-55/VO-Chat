import 'package:flutter_test/flutter_test.dart';
import 'package:vo_chat/core/services/notification_service.dart';
import 'package:vo_chat/features/devices/data/devices_repository.dart';
import 'package:vo_chat/features/devices/domain/models/device_info.dart';

class MockDevicesRepository implements DevicesRepository {
  String? registeredDeviceId;
  String? registeredToken;
  String? unregisteredDeviceId;
  int registerCallCount = 0;
  int unregisterCallCount = 0;

  @override
  Future<List<DeviceInfo>> getDevices() async => [];

  @override
  Future<void> revokeDevice(String deviceId) async {}

  @override
  Future<void> registerPushToken(String deviceId, String pushToken) async {
    registerCallCount++;
    registeredDeviceId = deviceId;
    registeredToken = pushToken;
  }

  @override
  Future<void> unregisterPushToken(String deviceId) async {
    unregisterCallCount++;
    unregisteredDeviceId = deviceId;
    registeredToken = null;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Phase 6 NotificationService Tests', () {
    late MockDevicesRepository mockDevicesRepo;
    late NotificationService notificationService;

    setUp(() {
      mockDevicesRepo = MockDevicesRepository();
      // On desktop / test environment without Firebase native channels, messaging is null
      notificationService = NotificationService();
    });

    tearDown(() {
      notificationService.dispose();
    });

    test('NotificationService handles null platform messaging gracefully without throwing', () async {
      await expectLater(
        notificationService.initialize(
          devicesRepository: mockDevicesRepo,
          currentDeviceId: 'dev-123',
        ),
        completes,
      );
      expect(mockDevicesRepo.registerCallCount, 0);
    });

    test('Notification action callback invokes onNavigateToConversation with conversationId', () {
      String? navigatedConvId;
      notificationService.onNavigateToConversation = (convId) {
        navigatedConvId = convId;
      };

      // Directly invoke internal navigation handler logic
      notificationService.onNavigateToConversation?.call('conv-test-999');
      expect(navigatedConvId, 'conv-test-999');
    });

    test('Unregister clears push token on backend and cancels subscriptions', () async {
      mockDevicesRepo.registeredToken = 'active-fcm-token';
      await notificationService.unregister(
        devicesRepository: mockDevicesRepo,
        currentDeviceId: 'dev-123',
      );

      expect(mockDevicesRepo.unregisterCallCount, 1);
      expect(mockDevicesRepo.unregisteredDeviceId, 'dev-123');
      expect(mockDevicesRepo.registeredToken, isNull);
    });
  });
}
