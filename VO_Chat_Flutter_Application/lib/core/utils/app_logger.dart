import 'package:flutter/foundation.dart';

class AppLogger {
  static bool _enabled = true;

  static void initialize({bool enabled = true}) {
    _enabled = enabled;
  }

  static void debug(String message, [dynamic error]) {
    if (_enabled && kDebugMode) {
      debugPrint('[DEBUG] ${_sanitize(message)}${error != null ? ' - $error' : ''}');
    }
  }

  static void info(String message) {
    if (_enabled) {
      debugPrint('[INFO] ${_sanitize(message)}');
    }
  }

  static void warn(String message, [dynamic error]) {
    debugPrint('[WARN] ${_sanitize(message)}${error != null ? ' - $error' : ''}');
  }

  static void error(String message, [dynamic error, StackTrace? stackTrace]) {
    debugPrint('[ERROR] ${_sanitize(message)}${error != null ? ' - $error' : ''}');
    if (stackTrace != null && kDebugMode) {
      debugPrint(stackTrace.toString());
    }
  }

  /// Scrubs common sensitive keys, tokens, or credentials from log strings
  static String _sanitize(String input) {
    return input
        .replaceAll(RegExp(r'Bearer\s+[A-Za-z0-9\-._~+/]+=*', caseSensitive: false), 'Bearer [REDACTED]')
        .replaceAll(RegExp(r'password["\s:=]+[^\s,}"]+', caseSensitive: false), 'password=[REDACTED]')
        .replaceAll(RegExp(r'privateKey["\s:=]+[^\s,}"]+', caseSensitive: false), 'privateKey=[REDACTED]')
        .replaceAll(RegExp(r'preKey["\s:=]+[^\s,}"]+', caseSensitive: false), 'preKey=[REDACTED]');
  }
}
