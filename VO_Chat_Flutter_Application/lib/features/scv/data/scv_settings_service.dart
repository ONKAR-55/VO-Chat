import 'package:flutter_secure_storage/flutter_secure_storage.dart';

enum ScvSessionTimeout {
  immediately('Immediately'),
  oneMinute('1 minute'),
  fiveMinutes('5 minutes'),
  fifteenMinutes('15 minutes'),
  afterDeviceLock('After locking the device');

  final String label;
  const ScvSessionTimeout(this.label);

  Duration? get duration => switch (this) {
        ScvSessionTimeout.oneMinute => const Duration(minutes: 1),
        ScvSessionTimeout.fiveMinutes => const Duration(minutes: 5),
        ScvSessionTimeout.fifteenMinutes => const Duration(minutes: 15),
        ScvSessionTimeout.immediately || ScvSessionTimeout.afterDeviceLock => null,
      };

  static ScvSessionTimeout fromLabel(String? label) {
    return ScvSessionTimeout.values.firstWhere(
      (v) => v.label == label,
      orElse: () => ScvSessionTimeout.immediately,
    );
  }
}

class ScvSettingsService {
  static const _kDefaultScvKey = 'vo_scv_default_enabled';
  static const _kSessionTimeoutKey = 'vo_scv_session_timeout';

  final FlutterSecureStorage _storage;
  final Map<String, String> _memoryFallback = {};
  bool _useMemoryFallback = false;

  ScvSettingsService({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  Future<void> _write(String key, String value) async {
    _memoryFallback[key] = value;
    if (!_useMemoryFallback) {
      try {
        await _storage.write(key: key, value: value);
      } catch (_) {
        _useMemoryFallback = true;
      }
    }
  }

  Future<String?> _read(String key) async {
    if (_memoryFallback.containsKey(key)) return _memoryFallback[key];
    if (!_useMemoryFallback) {
      try {
        final value = await _storage.read(key: key);
        if (value != null) _memoryFallback[key] = value;
        return value;
      } catch (_) {
        _useMemoryFallback = true;
      }
    }
    return _memoryFallback[key];
  }

  Future<bool> getDefaultScvEnabled() async {
    final val = await _read(_kDefaultScvKey);
    if (val == null) return true;
    return val == 'true';
  }

  Future<void> setDefaultScvEnabled(bool enabled) async {
    await _write(_kDefaultScvKey, enabled.toString());
  }

  Future<ScvSessionTimeout> getSessionTimeout() async {
    final label = await _read(_kSessionTimeoutKey);
    return ScvSessionTimeout.fromLabel(label);
  }

  Future<void> setSessionTimeout(ScvSessionTimeout timeout) async {
    await _write(_kSessionTimeoutKey, timeout.label);
  }
}
