import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vo_chat/core/config/app_config.dart';

void main() {
  group('AppConfig Tests', () {
    test('Default fromEnvironment loads development environment', () {
      final config = AppConfig.load();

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
        supabaseUrl: 'https://xyz.supabase.co',
        supabasePublishableKey: 'sbp_test_key_123',
        enableDebugLogging: false,
      );

      expect(config.isProduction, isTrue);
      expect(config.enableDebugLogging, isFalse);
      expect(config.apiBaseUrl, 'https://api.vochat.internal/api/v1');
      expect(config.hasSupabaseConfig, isTrue);
      expect(config.supabaseUrl, 'https://xyz.supabase.co');
      expect(config.supabasePublishableKey, 'sbp_test_key_123');
    });

    test('AppConfig loads Supabase credentials when dotenv is loaded', () {
      dotenv.loadFromString(
        envString: '''
SUPABASE_URL=https://myproject.supabase.co
SUPABASE_PUBLISHABLE_KEY=my-anon-key-abc
VO_ENV=staging
''',
      );

      final config = AppConfig.load();
      expect(config.supabaseUrl, 'https://myproject.supabase.co');
      expect(config.supabasePublishableKey, 'my-anon-key-abc');
      expect(config.hasSupabaseConfig, isTrue);
      expect(config.environment, Environment.staging);
    });

    test('Production environment defaults to Render server URL when VO_API_URL is omitted', () {
      dotenv.loadFromString(
        envString: '''
VO_ENV=prod
''',
      );

      final config = AppConfig.load();
      expect(config.environment, Environment.prod);
      expect(config.apiBaseUrl, 'https://vo-chat-server.onrender.com/api/v1');
      expect(config.socketBaseUrl, 'https://vo-chat-server.onrender.com');
    });
  });
}
