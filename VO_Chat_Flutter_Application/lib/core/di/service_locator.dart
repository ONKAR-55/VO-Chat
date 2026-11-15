import 'package:get_it/get_it.dart';
import '../config/app_config.dart';
import '../network/api_client.dart';
import '../platform/platform_info.dart';
import '../utils/app_logger.dart';

final GetIt sl = GetIt.instance;

Future<void> setupServiceLocator({AppConfig? config}) async {
  final appConfig = config ?? AppConfig.fromEnvironment();

  // Core Utilities
  AppLogger.initialize(enabled: appConfig.enableDebugLogging);

  if (!sl.isRegistered<AppConfig>()) {
    sl.registerSingleton<AppConfig>(appConfig);
  }

  if (!sl.isRegistered<PlatformInfo>()) {
    sl.registerLazySingleton<PlatformInfo>(() => PlatformInfo());
  }

  if (!sl.isRegistered<ApiClient>()) {
    sl.registerLazySingleton<ApiClient>(() => ApiClient(config: sl<AppConfig>()));
  }

  AppLogger.info('Service locator initialized for environment: ${appConfig.environment.name}');
}
