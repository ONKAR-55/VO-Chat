import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';
import '../utils/app_logger.dart';

abstract class BiometricAuthService {
  Future<bool> canAuthenticate();
  Future<bool> authenticate({required String localizedReason});
}

class LocalBiometricAuthService implements BiometricAuthService {
  final LocalAuthentication _localAuth;

  LocalBiometricAuthService({LocalAuthentication? auth})
      : _localAuth = auth ?? LocalAuthentication();

  @override
  Future<bool> canAuthenticate() async {
    try {
      final isSupported = await _localAuth.isDeviceSupported();
      final canCheck = await _localAuth.canCheckBiometrics;
      return isSupported || canCheck;
    } catch (e) {
      AppLogger.warn('Biometric capability check failed', e);
      return false;
    }
  }

  @override
  Future<bool> authenticate({required String localizedReason}) async {
    try {
      final didAuthenticate = await _localAuth.authenticate(
        localizedReason: localizedReason,
        biometricOnly: false,
        persistAcrossBackgrounding: true,
      );
      return didAuthenticate;
    } on PlatformException catch (e) {
      AppLogger.warn('Biometric authentication failed with platform code ${e.code}', e.message);
      return false;
    } catch (e) {
      AppLogger.warn('Biometric authentication unexpected error', e);
      return false;
    }
  }
}
