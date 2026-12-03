import 'package:flutter/foundation.dart';
import '../../../../core/crypto/e2ee_engine.dart';
import '../../../../core/di/service_locator.dart';
import '../../../../core/errors/exceptions.dart';
import '../../../../core/services/supabase_auth_service.dart';
import '../../../messaging/data/key_bundles_remote_data_source.dart';
import '../../../messaging/data/socket_service.dart';
import '../../domain/models/auth_user.dart';
import '../../domain/repositories/auth_repository.dart';

enum AuthStatus {
  initial,
  authenticating,
  authenticated,
  unauthenticated,
  error,
}

class AuthProvider extends ChangeNotifier {
  final AuthRepository _repository;

  AuthStatus _status = AuthStatus.initial;
  AuthUser? _currentUser;
  String? _errorMessage;

  AuthProvider(this._repository);

  AuthStatus get status => _status;
  AuthUser? get currentUser => _currentUser;
  String? get errorMessage => _errorMessage;
  bool get isAuthenticated => _status == AuthStatus.authenticated;

  Future<void> checkAuthStatus() async {
    _status = AuthStatus.authenticating;
    notifyListeners();

    try {
      final isAuth = await _repository.isAuthenticated();
      if (isAuth) {
        _currentUser = await _repository.getCurrentUser();
        _status = AuthStatus.authenticated;
      } else {
        _status = AuthStatus.unauthenticated;
      }
    } catch (e) {
      _errorMessage = e.toString();
      _status = AuthStatus.unauthenticated;
    }
    notifyListeners();
  }

  Future<bool> checkPhoneRegistered(String phoneNumber) async {
    return _repository.checkPhoneExists(phoneNumber);
  }

  Future<void> sendOtp(String phoneNumber) async {
    try {
      await _repository.sendOtp(phoneNumber);
    } on ServerException catch (e) {
      // Only fall back to client-side Supabase SDK if backend explicitly lacks Supabase config
      if (e.message.contains('not configured on the server') && sl.isRegistered<SupabaseAuthService>()) {
        await sl<SupabaseAuthService>().sendPhoneOtp(phoneNumber);
        return;
      }
      rethrow;
    }
  }

  Future<String> verifyOtp(String phoneNumber, String otp) async {
    try {
      return await _repository.verifyOtp(
        phoneNumber: phoneNumber,
        otpCode: otp,
      );
    } on ServerException catch (e) {
      if (e.message.contains('not configured on the server') && sl.isRegistered<SupabaseAuthService>()) {
        return await sl<SupabaseAuthService>().verifyPhoneOtp(
          normalizedE164Phone: phoneNumber,
          otpCode: otp,
        );
      }
      rethrow;
    }
  }

  Future<bool> register({
    required String phoneNumber,
    required String password,
    String? displayName,
    String? supabaseToken,
  }) async {
    _status = AuthStatus.authenticating;
    _errorMessage = null;
    notifyListeners();

    try {
      _currentUser = await _repository.register(
        phoneNumber: phoneNumber,
        password: password,
        displayName: displayName,
        supabaseToken: supabaseToken,
      );
      _status = AuthStatus.authenticated;
      notifyListeners();
      _publishE2eeKeysInBackground();
      return true;
    } catch (e) {
      _errorMessage = _cleanErrorMessage(e);
      _status = AuthStatus.error;
      notifyListeners();
      return false;
    }
  }

  Future<bool> login({
    required String phoneNumber,
    required String password,
  }) async {
    _status = AuthStatus.authenticating;
    _errorMessage = null;
    notifyListeners();

    try {
      _currentUser = await _repository.login(
        phoneNumber: phoneNumber,
        password: password,
      );
      _status = AuthStatus.authenticated;
      notifyListeners();
      _publishE2eeKeysInBackground();
      return true;
    } catch (e) {
      _errorMessage = _cleanErrorMessage(e);
      _status = AuthStatus.error;
      notifyListeners();
      return false;
    }
  }

  Future<void> logout() async {
    if (sl.isRegistered<SocketService>()) {
      sl<SocketService>().disconnect();
    }
    await _repository.logout();
    _currentUser = null;
    _status = AuthStatus.unauthenticated;
    notifyListeners();
  }

  Future<void> _publishE2eeKeysInBackground() async {
    try {
      if (sl.isRegistered<E2eeEngine>() && sl.isRegistered<KeyBundlesRemoteDataSource>()) {
        final engine = sl<E2eeEngine>();
        await engine.initializeKeysIfNeeded();
        final bundle = await engine.exportPublishableBundle();
        final remote = sl<KeyBundlesRemoteDataSource>();
        await remote.publishBundle(bundle);
      }
    } catch (_) {
      // Background key publication failure can be retried on next session
    }
  }

  String _cleanErrorMessage(dynamic error) {
    final str = error.toString();
    if (str.contains('AppException:')) {
      return str.replaceFirst('AppException:', '').trim();
    }
    if (str.contains('ServerException:')) {
      return str.replaceFirst('ServerException:', '').trim();
    }
    return str;
  }
}
