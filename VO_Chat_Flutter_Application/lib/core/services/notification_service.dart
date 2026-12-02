// ignore_for_file: deprecated_member_use
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import '../../firebase_options.dart';
import '../../features/devices/data/devices_repository.dart';
import '../utils/app_logger.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } catch (_) {
    // Already initialized or running in test environment
  }
  debugPrint(
    '[NOTIFICATION-BG] Remote message received in background: id=${message.messageId}, '
    'conv=${message.data['conversationId']}, type=${message.data['type']}',
  );
}

class NotificationService {
  final FirebaseMessaging? _messaging;
  StreamSubscription<String>? _tokenRefreshSubscription;
  StreamSubscription<RemoteMessage>? _foregroundSubscription;
  StreamSubscription<RemoteMessage>? _openedAppSubscription;

  void Function(String conversationId)? onNavigateToConversation;
  void Function(RemoteMessage message)? onMessageReceived;

  NotificationService({FirebaseMessaging? messaging})
      : _messaging = messaging ?? _safeGetInstance();

  static FirebaseMessaging? _safeGetInstance() {
    if (kIsWeb) return null;
    if (defaultTargetPlatform != TargetPlatform.android &&
        defaultTargetPlatform != TargetPlatform.iOS) {
      return null;
    }
    try {
      if (Firebase.apps.isNotEmpty) {
        return FirebaseMessaging.instance;
      }
    } catch (_) {}
    return null;
  }

  /// Initializes push notification listeners, requests OS permission,
  /// and registers the device FCM push token with the backend.
  Future<void> initialize({
    required DevicesRepository devicesRepository,
    required String currentDeviceId,
  }) async {
    if (_messaging == null) {
      AppLogger.warn('FirebaseMessaging is not supported on this platform or environment. Skipping.');
      return;
    }

    try {
      // Set background handler
      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

      // Request runtime notification permission (Android 13+ & iOS)
      final settings = await _messaging.requestPermission(
        alert: true,
        announcement: false,
        badge: true,
        carPlay: false,
        criticalAlert: false,
        provisional: false,
        sound: true,
      );

      AppLogger.info(
        'Push notification permission status: ${settings.authorizationStatus}',
      );

      // Fetch FCM registration token
      final token = await _messaging.getToken();
      if (token != null && token.isNotEmpty) {
        AppLogger.debug('FCM registration token obtained (length=${token.length})');
        await devicesRepository.registerPushToken(currentDeviceId, token);
        AppLogger.info('Registered FCM push token with backend device endpoint');
      }

      // Listen for token refresh/rotation
      _tokenRefreshSubscription?.cancel();
      _tokenRefreshSubscription = _messaging.onTokenRefresh.listen((newToken) async {
        AppLogger.info('FCM token rotated by provider');
        try {
          await devicesRepository.registerPushToken(currentDeviceId, newToken);
        } catch (e) {
          AppLogger.error('Failed to register rotated push token with backend', e);
        }
      });

      // Foreground message listener
      _foregroundSubscription?.cancel();
      _foregroundSubscription = FirebaseMessaging.onMessage.listen((message) {
        AppLogger.debug(
          'Foreground push notification received: ${message.notification?.title} - ${message.notification?.body}',
        );
        onMessageReceived?.call(message);
      });

      // Tapped notification while app is in background
      _openedAppSubscription?.cancel();
      _openedAppSubscription = FirebaseMessaging.onMessageOpenedApp.listen((message) {
        _handleNotificationAction(message);
      });

      // Check if app was launched from a terminated state notification tap
      final initialMessage = await _messaging.getInitialMessage();
      if (initialMessage != null) {
        _handleNotificationAction(initialMessage);
      }
    } catch (e, stack) {
      AppLogger.error('Failed to initialize NotificationService', e, stack);
    }
  }

  void _handleNotificationAction(RemoteMessage message) {
    final conversationId = message.data['conversationId'] as String?;
    if (conversationId != null && conversationId.isNotEmpty) {
      AppLogger.info('Notification action triggered for conversation: $conversationId');
      onNavigateToConversation?.call(conversationId);
    }
  }

  /// Cleans up subscriptions and removes the device push token on logout
  Future<void> unregister({
    required DevicesRepository devicesRepository,
    required String currentDeviceId,
  }) async {
    await _tokenRefreshSubscription?.cancel();
    await _foregroundSubscription?.cancel();
    await _openedAppSubscription?.cancel();
    _tokenRefreshSubscription = null;
    _foregroundSubscription = null;
    _openedAppSubscription = null;

    try {
      await devicesRepository.unregisterPushToken(currentDeviceId);
      AppLogger.info('Removed device push token from backend');
    } catch (e) {
      AppLogger.warn('Failed to unregister push token on backend: $e');
    }
  }

  void dispose() {
    _tokenRefreshSubscription?.cancel();
    _foregroundSubscription?.cancel();
    _openedAppSubscription?.cancel();
  }
}
