import 'package:flutter/widgets.dart';
import '../../../../core/security/biometric_auth_service.dart';

enum ScvState {
  disabled,
  concealed,
  authenticating,
  revealed,
  lockedOut,
}

class ScvController extends ChangeNotifier with WidgetsBindingObserver {
  final BiometricAuthService biometricService;

  ScvState _state = ScvState.disabled;
  bool _isScvEnabled = false;
  String? _errorMessage;

  ScvController({required this.biometricService}) {
    WidgetsBinding.instance.addObserver(this);
  }

  ScvState get state => _state;
  bool get isScvEnabled => _isScvEnabled;
  bool get isConcealed => _state == ScvState.concealed || _state == ScvState.authenticating || _state == ScvState.lockedOut;
  bool get isRevealed => _state == ScvState.revealed || _state == ScvState.disabled;
  String? get errorMessage => _errorMessage;

  void initialize(bool scvEnabled) {
    _isScvEnabled = scvEnabled;
    if (_isScvEnabled) {
      _state = ScvState.concealed;
    } else {
      _state = ScvState.disabled;
    }
    _errorMessage = null;
    notifyListeners();
  }

  Future<bool> requestReveal() async {
    if (!_isScvEnabled) {
      _state = ScvState.disabled;
      notifyListeners();
      return true;
    }

    _state = ScvState.authenticating;
    _errorMessage = null;
    notifyListeners();

    try {
      final success = await biometricService.authenticate(
        localizedReason: 'Scan your fingerprint or face to view this secure conversation',
      );

      if (success) {
        _state = ScvState.revealed;
        _errorMessage = null;
        notifyListeners();
        return true;
      } else {
        _state = ScvState.concealed;
        _errorMessage = 'Authentication was cancelled or not recognized';
        notifyListeners();
        return false;
      }
    } catch (e) {
      _state = ScvState.concealed;
      _errorMessage = 'Authentication failed: $e';
      notifyListeners();
      return false;
    }
  }

  void conceal() {
    if (_isScvEnabled) {
      _state = ScvState.concealed;
      notifyListeners();
    }
  }

  void updateScvPreference(bool enabled) {
    _isScvEnabled = enabled;
    if (enabled) {
      _state = ScvState.concealed;
    } else {
      _state = ScvState.disabled;
    }
    notifyListeners();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Fail-closed: conceal on backgrounding or screen lock
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      conceal();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}
