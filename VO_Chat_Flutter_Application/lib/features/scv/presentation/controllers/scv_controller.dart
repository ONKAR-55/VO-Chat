import 'package:flutter/widgets.dart';
import '../../../../core/security/biometric_auth_service.dart';
import '../../data/scv_settings_service.dart';

enum ScvState {
  disabled,
  concealed,
  authenticating,
  revealed,
  lockedOut,
}

class ScvController extends ChangeNotifier with WidgetsBindingObserver {
  final BiometricAuthService biometricService;
  final DateTime Function() _now;

  ScvState _state = ScvState.disabled;
  bool _isScvEnabled = false;
  ScvSessionTimeout sessionTimeout;
  DateTime? _backgroundedAt;
  String? _errorMessage;

  ScvController({
    required this.biometricService,
    this.sessionTimeout = ScvSessionTimeout.immediately,
    DateTime Function()? nowProvider,
  }) : _now = nowProvider ?? DateTime.now {
    WidgetsBinding.instance.addObserver(this);
  }

  ScvState get state => _state;
  bool get isScvEnabled => _isScvEnabled;
  bool get isConcealed =>
      _state == ScvState.concealed ||
      _state == ScvState.authenticating ||
      _state == ScvState.lockedOut;
  bool get isRevealed => _state == ScvState.revealed || _state == ScvState.disabled;
  String? get errorMessage => _errorMessage;

  void updateSessionTimeout(ScvSessionTimeout timeout) {
    sessionTimeout = timeout;
    _backgroundedAt = null;
  }

  void initialize(bool scvEnabled) {
    _isScvEnabled = scvEnabled;
    if (_isScvEnabled) {
      _state = ScvState.concealed;
    } else {
      _state = ScvState.disabled;
    }
    _backgroundedAt = null;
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
        _backgroundedAt = null;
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
      _backgroundedAt = null;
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
    _backgroundedAt = null;
    notifyListeners();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_isScvEnabled) return;

    switch (sessionTimeout) {
      case ScvSessionTimeout.immediately:
        // Fail-closed: conceal immediately on any backgrounding/inactive event
        if (state == AppLifecycleState.paused ||
            state == AppLifecycleState.inactive ||
            state == AppLifecycleState.detached) {
          conceal();
        }
      case ScvSessionTimeout.afterDeviceLock:
        // Conceal when the device screen is locked / app enters paused or detached state
        if (state == AppLifecycleState.paused || state == AppLifecycleState.detached) {
          conceal();
        }
      case ScvSessionTimeout.oneMinute:
      case ScvSessionTimeout.fiveMinutes:
      case ScvSessionTimeout.fifteenMinutes:
        if (state == AppLifecycleState.detached) {
          conceal();
        } else if (state == AppLifecycleState.paused) {
          _backgroundedAt ??= _now();
        } else if (state == AppLifecycleState.resumed) {
          final bgAt = _backgroundedAt;
          final maxDuration = sessionTimeout.duration;
          _backgroundedAt = null;
          if (bgAt != null && maxDuration != null && _now().difference(bgAt) >= maxDuration) {
            conceal();
          }
        }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}
