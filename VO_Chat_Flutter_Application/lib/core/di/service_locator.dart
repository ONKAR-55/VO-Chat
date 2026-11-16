import 'package:get_it/get_it.dart';
import '../config/app_config.dart';
import '../network/api_client.dart';
import '../platform/platform_info.dart';
import '../utils/app_logger.dart';
import '../../features/authentication/data/auth_local_data_source.dart';
import '../../features/authentication/data/auth_remote_data_source.dart';
import '../../features/authentication/data/auth_repository_impl.dart';
import '../../features/authentication/domain/repositories/auth_repository.dart';
import '../../features/authentication/presentation/providers/auth_provider.dart';
import '../../features/devices/data/devices_repository.dart';
import '../../features/conversations/data/conversations_repository.dart';
import '../../features/conversations/presentation/providers/conversations_provider.dart';
import '../../features/messaging/data/messaging_repository.dart';
import '../../features/messaging/data/socket_service.dart';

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

  // Authentication & Devices Layer
  if (!sl.isRegistered<AuthLocalDataSource>()) {
    sl.registerLazySingleton<AuthLocalDataSource>(() => InMemoryAuthLocalDataSource());
  }

  if (!sl.isRegistered<AuthRemoteDataSource>()) {
    sl.registerLazySingleton<AuthRemoteDataSource>(
      () => AuthRemoteDataSourceImpl(sl<ApiClient>()),
    );
  }

  if (!sl.isRegistered<AuthRepository>()) {
    sl.registerLazySingleton<AuthRepository>(
      () => AuthRepositoryImpl(
        remoteDataSource: sl<AuthRemoteDataSource>(),
        localDataSource: sl<AuthLocalDataSource>(),
        apiClient: sl<ApiClient>(),
        platformInfo: sl<PlatformInfo>(),
      ),
    );
  }

  if (!sl.isRegistered<DevicesRepository>()) {
    sl.registerLazySingleton<DevicesRepository>(
      () => DevicesRepositoryImpl(sl<ApiClient>()),
    );
  }

  if (!sl.isRegistered<AuthProvider>()) {
    sl.registerLazySingleton<AuthProvider>(
      () => AuthProvider(sl<AuthRepository>()),
    );
  }

  // Phase 3: Conversations & Messaging Layer
  if (!sl.isRegistered<ConversationsRepository>()) {
    sl.registerLazySingleton<ConversationsRepository>(
      () => ConversationsRepositoryImpl(sl<ApiClient>()),
    );
  }

  if (!sl.isRegistered<SocketService>()) {
    sl.registerLazySingleton<SocketService>(
      () => SocketServiceImpl(sl<AppConfig>()),
    );
  }

  if (!sl.isRegistered<MessagingRepository>()) {
    sl.registerLazySingleton<MessagingRepository>(
      () => MessagingRepositoryImpl(sl<ApiClient>()),
    );
  }

  if (!sl.isRegistered<ConversationsProvider>()) {
    sl.registerLazySingleton<ConversationsProvider>(
      () => ConversationsProvider(sl<ConversationsRepository>()),
    );
  }

  AppLogger.info('Service locator initialized for environment: ${appConfig.environment.name}');
}
