import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';
import 'app/app.dart';
import 'core/di/service_locator.dart';
import 'core/utils/app_logger.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Safely load .env file if available
  try {
    await dotenv.load(fileName: '.env');
  } catch (e) {
    // If .env file is missing or in test mode, continue with environment defaults
    debugPrint('[CONFIG] .env file not loaded or not found ($e). Using defaults.');
  }

  // Initialize Firebase
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    AppLogger.info('Firebase initialized successfully');
  } catch (e) {
    AppLogger.warn('Firebase initialization skipped or failed: $e');
  }

  try {
    await setupServiceLocator();
    AppLogger.info('VO Chat mobile client initialized successfully');
  } catch (e, stack) {
    AppLogger.error('Failed to initialize application dependencies', e, stack);
  }

  runApp(const VoChatApp());
}
