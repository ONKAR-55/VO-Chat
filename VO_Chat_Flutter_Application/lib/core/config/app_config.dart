import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

enum Environment {
  dev,
  staging,
  prod,
}

class AppConfig {
  static const String defaultProdApiUrl = 'https://vo-chat-server.onrender.com/api/v1';
  static const String defaultProdSocketUrl = 'https://vo-chat-server.onrender.com';
  static const String defaultDevApiUrl = 'http://10.0.2.2:3000/api/v1';
  static const String defaultDevSocketUrl = 'http://10.0.2.2:3000';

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
    this.networkTimeout = const Duration(seconds: 45),
  });

  /// Factory configured from flutter_dotenv (.env file) with fallback
  /// to compile-time flags (--dart-define) and environment-appropriate defaults.
  factory AppConfig.load() {
    final envMap = dotenv.isInitialized ? dotenv.env : const <String, String>{};

    final envStr = envMap['VO_ENV'] ??
        const String.fromEnvironment('VO_ENV', defaultValue: kReleaseMode ? 'prod' : 'dev');

    final env = switch (envStr.toLowerCase()) {
      'prod' || 'production' => Environment.prod,
      'staging' => Environment.staging,
      _ => Environment.dev,
    };

    final fallbackApi = env == Environment.prod ? defaultProdApiUrl : defaultDevApiUrl;
    final fallbackSocket = env == Environment.prod ? defaultProdSocketUrl : defaultDevSocketUrl;

    const defineApi = String.fromEnvironment('VO_API_URL');
    const defineSocket = String.fromEnvironment('VO_SOCKET_URL');

    final apiUrl = (envMap['VO_API_URL'] != null && envMap['VO_API_URL']!.isNotEmpty)
        ? envMap['VO_API_URL']!
        : (defineApi.isNotEmpty ? defineApi : fallbackApi);
    final socketUrl = (envMap['VO_SOCKET_URL'] != null && envMap['VO_SOCKET_URL']!.isNotEmpty)
        ? envMap['VO_SOCKET_URL']!
        : (defineSocket.isNotEmpty ? defineSocket : fallbackSocket);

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
