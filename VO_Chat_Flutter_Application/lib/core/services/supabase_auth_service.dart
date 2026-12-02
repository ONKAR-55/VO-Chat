import 'package:supabase_flutter/supabase_flutter.dart';
import '../config/app_config.dart';
import '../utils/app_logger.dart';

class SupabaseAuthService {
  final AppConfig config;
  bool _isInitialized = false;

  SupabaseAuthService({required this.config});

  bool get isInitialized => _isInitialized;

  Future<void> init() async {
    final url = config.supabaseUrl;
    final key = config.supabasePublishableKey;

    if (url.isEmpty || key.isEmpty) {
      AppLogger.warn('Supabase credentials not set. Supabase phone OTP will operate in local/mock mode.');
      return;
    }

    try {
      // Check if already initialized by Flutter
      if (Supabase.instance.isInitialized) {
        _isInitialized = true;
        return;
      }

      await Supabase.initialize(
        url: url,
        publishableKey: key,
        authOptions: const FlutterAuthClientOptions(
          authFlowType: AuthFlowType.implicit,
        ),
      );
      _isInitialized = true;
      AppLogger.info('Supabase client initialized successfully.');
    } catch (e) {
      AppLogger.warn('Supabase client initialization skipped/failed: $e');
      _isInitialized = false;
    }
  }

  /// Sends 6-digit SMS OTP to target phone number via Twilio / Supabase Verify
  Future<void> sendPhoneOtp(String normalizedE164Phone) async {
    AppLogger.info('Dispatching Supabase phone OTP');

    if (!_isInitialized) {
      if (config.isProduction) {
        throw StateError('Supabase phone verification is not configured for production.');
      }
      AppLogger.info('Supabase client not active. Local dev/test OTP mode enabled.');
      return;
    }

    try {
      await Supabase.instance.client.auth.signInWithOtp(
        phone: normalizedE164Phone,
      );
    } catch (e) {
      AppLogger.error('Failed to dispatch Supabase phone OTP: $e');
      rethrow;
    }
  }

  /// Verifies 6-digit SMS code and returns verified Supabase session token
  Future<String> verifyPhoneOtp({
    required String normalizedE164Phone,
    required String otpCode,
  }) async {
    AppLogger.info('Verifying Supabase phone OTP');

    // Local dev/test mock fallback ONLY when Supabase is uninitialized and not in production
    if (!_isInitialized) {
      if (config.isProduction) {
        throw StateError('Supabase phone verification is not configured for production.');
      }
      return 'mock-supabase-token-verified';
    }

    try {
      final res = await Supabase.instance.client.auth.verifyOTP(
        phone: normalizedE164Phone,
        token: otpCode,
        type: OtpType.sms,
      );

      final token = res.session?.accessToken;
      if (token == null || token.isEmpty) {
        throw StateError('Supabase OTP verification did not yield an active session token.');
      }
      return token;
    } catch (e) {
      AppLogger.error('Supabase OTP verification failed: $e');
      rethrow;
    }
  }
}
