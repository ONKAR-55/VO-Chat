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
  final bool enableDebugLogging;
  final Duration networkTimeout;

  const AppConfig({
    required this.environment,
    required this.appName,
    required this.apiBaseUrl,
    required this.socketBaseUrl,
    this.enableDebugLogging = true,
    this.networkTimeout = const Duration(seconds: 15),
  });

  /// Factory configured from compile-time environment flags (--dart-define)
  /// with privacy-safe development defaults.
  factory AppConfig.fromEnvironment() {
    const envString = String.fromEnvironment('VO_ENV', defaultValue: 'dev');
    final env = switch (envString.toLowerCase()) {
      'prod' || 'production' => Environment.prod,
      'staging' => Environment.staging,
      _ => Environment.dev,
    };

    const defaultDevApi = 'http://10.0.2.2:3000/api/v1'; // Android emulator localhost
    const defaultDevSocket = 'http://10.0.2.2:3000';

    return AppConfig(
      environment: env,
      appName: 'VO Chat',
      apiBaseUrl: const String.fromEnvironment('VO_API_URL', defaultValue: defaultDevApi),
      socketBaseUrl: const String.fromEnvironment('VO_SOCKET_URL', defaultValue: defaultDevSocket),
      enableDebugLogging: env != Environment.prod,
    );
  }

  bool get isProduction => environment == Environment.prod;
  bool get isDevelopment => environment == Environment.dev;
}
