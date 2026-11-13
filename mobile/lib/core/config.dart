/// Runtime configuration for the mobile client.
///
/// The API base URL can be overridden at build time:
///   flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000
///
/// Defaults mirror the web client (`NEXT_PUBLIC_API_URL`): the local
/// FastAPI backend on port 8000. Android emulators reach the host machine
/// via `10.0.2.2`, so that alias is the default for Android builds.
const String kApiBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'http://10.0.2.2:8000',
);

/// Maximum receipt attachment size in bytes (mirrors the web "Maks 5 MB" rule).
const int kMaxReceiptBytes = 5 * 1024 * 1024;
