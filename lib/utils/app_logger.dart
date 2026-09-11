import 'dart:developer' as developer;

import 'package:flutter/foundation.dart';

/// Minimal logging facade: verbose output only in debug builds, errors always.
class AppLogger {
  AppLogger._();

  /// Debug-level message; compiled out of release builds.
  static void d(String message, {String tag = 'kottab'}) {
    if (kDebugMode) {
      developer.log(message, name: tag);
    }
  }

  /// Error-level message; always recorded.
  static void e(
    String message, {
    Object? error,
    StackTrace? stackTrace,
    String tag = 'kottab',
  }) {
    developer.log(
      message,
      name: tag,
      error: error,
      stackTrace: stackTrace,
      level: 1000,
    );
  }
}
