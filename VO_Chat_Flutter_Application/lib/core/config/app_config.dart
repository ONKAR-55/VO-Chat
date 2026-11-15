import 'package:flutter_dotenv/flutter_dotenv.dart';

enum Environment {
  dev,
  staging,
  prod,
}

class AppConfig {
  final Environment environment;
  final String appName;
  final String apiBaseUrl;
  final String socketBaseUrl;
  final String supabaseUrl;
  final String supabasePublishableKey;
  final bool enableDebugLogging;
  final Duration networkTimeout;

  const AppConfig({
    required this.environment,
    required this.appName,
    required this.apiBaseUrl,
    required this.socketBaseUrl,
    this.supabaseUrl = '',
    this.supabasePublishableKey = '',
    this.enableDebugLogging = true,
    this.networkTimeout = const Duration(seconds: 15),
  });

  /// Factory configured from flutter_dotenv (.env file) with fallback
  /// to compile-time flags (--dart-define) and safe dev defaults.
  factory AppConfig.load() {
    final envMap = dotenv.isInitialized ? dotenv.env : const <String, String>{};

    final envStr = envMap['VO_ENV'] ??
        const String.fromEnvironment('VO_ENV', defaultValue: 'dev');

    final env = switch (envStr.toLowerCase()) {
      'prod' || 'production' => Environment.prod,
      'staging' => Environment.staging,
      _ => Environment.dev,
    };

    const defaultDevApi = 'http://10.0.2.2:3000/api/v1';
    const defaultDevSocket = 'http://10.0.2.2:3000';

    final apiUrl = envMap['VO_API_URL'] ??
        const String.fromEnvironment('VO_API_URL', defaultValue: defaultDevApi);
    final socketUrl = envMap['VO_SOCKET_URL'] ??
        const String.fromEnvironment('VO_SOCKET_URL', defaultValue: defaultDevSocket);

    final supabaseUrl = envMap['SUPABASE_URL'] ??
        const String.fromEnvironment('SUPABASE_URL', defaultValue: '');
    final supabaseKey = envMap['SUPABASE_PUBLISHABLE_KEY'] ??
        envMap['SUPABASE_ANON_KEY'] ??
        const String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY', defaultValue: '');

    return AppConfig(
      environment: env,
      appName: 'VO Chat',
      apiBaseUrl: apiUrl,
      socketBaseUrl: socketUrl,
      supabaseUrl: supabaseUrl,
      supabasePublishableKey: supabaseKey,
      enableDebugLogging: env != Environment.prod,
    );
  }

  /// Backward-compatible alias for fromEnvironment()
  factory AppConfig.fromEnvironment() => AppConfig.load();

  bool get isProduction => environment == Environment.prod;
  bool get isDevelopment => environment == Environment.dev;
  bool get hasSupabaseConfig => supabaseUrl.isNotEmpty && supabasePublishableKey.isNotEmpty;
}
