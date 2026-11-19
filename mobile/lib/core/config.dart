/// Runtime configuration for the mobile client.
///
/// The Flutter app talks to the same FastAPI backend as the web client.
/// The base URL can be overridden three ways (first wins):
/// 1. `--dart-define=API_URL=https://api.example.com` (release/demo builds)
/// 2. `String.fromEnvironment("API_URL")` baked at compile time
/// 3. Platform default for local development (Android emulator uses
///    10.0.2.2 to reach the host machine's localhost).
library;

import 'dart:io' show Platform;

String get apiBaseUrl {
  const compiled = String.fromEnvironment('API_URL');
  if (compiled.isNotEmpty) return compiled;
  if (Platform.isAndroid) return 'http://10.0.2.2:8000';
  return 'http://localhost:8000';
}
