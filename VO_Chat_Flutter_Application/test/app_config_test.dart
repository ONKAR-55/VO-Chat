import 'package:flutter_test/flutter_test.dart';
import 'package:vo_chat/core/config/app_config.dart';

void main() {
  group('AppConfig Tests', () {
    test('Default fromEnvironment loads development environment', () {
      final config = AppConfig.fromEnvironment();

      expect(config.environment, Environment.dev);
      expect(config.appName, 'VO Chat');
      expect(config.isDevelopment, isTrue);
      expect(config.isProduction, isFalse);
      expect(config.apiBaseUrl, isNotEmpty);
    });

    test('Custom config parameters are respected', () {
      const config = AppConfig(
        environment: Environment.prod,
        appName: 'VO Chat Prod',
        apiBaseUrl: 'https://api.vochat.internal/api/v1',
        socketBaseUrl: 'https://socket.vochat.internal',
        enableDebugLogging: false,
      );

      expect(config.isProduction, isTrue);
      expect(config.enableDebugLogging, isFalse);
      expect(config.apiBaseUrl, 'https://api.vochat.internal/api/v1');
    });
  });
}
