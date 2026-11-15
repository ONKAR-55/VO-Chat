import 'package:flutter/material.dart';
import 'app/app.dart';
import 'core/di/service_locator.dart';
import 'core/utils/app_logger.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await setupServiceLocator();
    AppLogger.info('VO Chat mobile client initialized successfully');
  } catch (e, stack) {
    AppLogger.error('Failed to initialize application dependencies', e, stack);
  }

  runApp(const VoChatApp());
}
