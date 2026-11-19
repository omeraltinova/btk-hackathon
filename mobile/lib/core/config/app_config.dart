import 'package:flutter/foundation.dart';

/// Runtime API configuration for Cüzdan Koçu mobile.
///
/// Resolution order:
/// 1. Explicit user-saved custom server URL (for LAN/physical device/staging).
/// 2. Compile-time `--dart-define=API_URL=https://...`.
/// 3. Platform default: `http://10.0.2.2:8000` on Android emulator,
///    `http://localhost:8000` on iOS Simulator, macOS, and Web.
class AppConfig {
  AppConfig._();

  static const String _envApiUrl = String.fromEnvironment('API_URL');

  static String get defaultApiUrl {
    if (_envApiUrl.trim().isNotEmpty) {
      return normalizeBaseUrl(_envApiUrl);
    }
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:8000';
    }
    return 'http://localhost:8000';
  }

  static String normalizeBaseUrl(String raw) {
    var trimmed = raw.trim();
    if (trimmed.isEmpty) return defaultApiUrl;
    if (!trimmed.startsWith('http://') && !trimmed.startsWith('https://')) {
      trimmed = 'http://$trimmed';
    }
    while (trimmed.endsWith('/')) {
      trimmed = trimmed.substring(0, trimmed.length - 1);
    }
    return trimmed;
  }

  /// Resolves an API or media path against [baseUrl].
  ///
  /// On Android emulators, backend URLs pointing at `http://localhost:9000`
  /// (MinIO public endpoint) are remapped to the same host as [baseUrl] so
  /// receipt previews and coach illustrations load cleanly on emulator devices.
  static String resolveUrl(String pathOrUrl, String baseUrl) {
    final cleanBase = normalizeBaseUrl(baseUrl);
    if (pathOrUrl.startsWith('http://') || pathOrUrl.startsWith('https://')) {
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        final uri = Uri.tryParse(pathOrUrl);
        final baseUri = Uri.tryParse(cleanBase);
        if (uri != null &&
            baseUri != null &&
            (uri.host == 'localhost' || uri.host == '127.0.0.1') &&
            baseUri.host != 'localhost' &&
            baseUri.host != '127.0.0.1') {
          return uri.replace(host: baseUri.host).toString();
        }
      }
      return pathOrUrl;
    }
    if (pathOrUrl.startsWith('/')) {
      return '$cleanBase$pathOrUrl';
    }
    return '$cleanBase/$pathOrUrl';
  }
}
