import 'package:flutter/foundation.dart';

/// Runtime configuration. The API origin can be overridden at build or run time
/// with `--dart-define=API_BASE_URL=http://192.168.1.10:8000`.
abstract final class AppConfig {
  static const String _override = String.fromEnvironment('API_BASE_URL');

  static String get apiBaseUrl {
    if (_override.isNotEmpty) return _override;
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      // Android emulators reach the host machine through 10.0.2.2.
      return 'http://10.0.2.2:8000';
    }
    return 'http://localhost:8000';
  }
}
