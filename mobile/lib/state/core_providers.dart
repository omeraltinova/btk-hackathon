import 'dart:io';

import 'package:cuzdan_kocu/core/config/app_config.dart';
import 'package:cuzdan_kocu/core/network/api_client.dart';
import 'package:cuzdan_kocu/core/storage/local_store.dart';
import 'package:cuzdan_kocu/state/auth_controller.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Overridden in `main.dart` after `SharedPreferences.getInstance()`.
final localStoreProvider = Provider<LocalStore>((ref) {
  throw UnimplementedError('localStoreProvider must be overridden at startup');
});

class ApiBaseUrlNotifier extends Notifier<String> {
  @override
  String build() {
    final store = ref.watch(localStoreProvider);
    final saved = store.readCustomApiUrl();
    if (saved != null && saved.trim().isNotEmpty) {
      return AppConfig.normalizeBaseUrl(saved);
    }
    return AppConfig.defaultApiUrl;
  }

  Future<void> setBaseUrl(String raw) async {
    final store = ref.read(localStoreProvider);
    if (raw.trim().isEmpty) {
      await store.writeCustomApiUrl(null);
      state = AppConfig.defaultApiUrl;
      return;
    }
    final normalized = AppConfig.normalizeBaseUrl(raw);
    await store.writeCustomApiUrl(normalized);
    state = normalized;
  }

  Future<void> resetToDefault() async {
    await ref.read(localStoreProvider).writeCustomApiUrl(null);
    state = AppConfig.defaultApiUrl;
  }
}

final apiBaseUrlProvider = NotifierProvider<ApiBaseUrlNotifier, String>(
  ApiBaseUrlNotifier.new,
);

/// Binary light/dark theme mode (default: explicit light warm ledger paper).
class ThemeModeNotifier extends Notifier<ThemeMode> {
  @override
  ThemeMode build() {
    final saved = ref.watch(localStoreProvider).readThemeMode();
    return saved == 'dark' ? ThemeMode.dark : ThemeMode.light;
  }

  Future<void> toggle() async {
    final next = state == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    state = next;
    await ref
        .read(localStoreProvider)
        .writeThemeMode(next == ThemeMode.dark ? 'dark' : 'light');
  }
}

final themeModeProvider = NotifierProvider<ThemeModeNotifier, ThemeMode>(
  ThemeModeNotifier.new,
);

final apiClientProvider = Provider<ApiClient>((ref) {
  return ApiClient(
    resolveBaseUrl: () => ref.read(apiBaseUrlProvider),
    resolveToken: ({bool useActiveProfile = true}) async {
      final auth = ref.read(authProvider);
      if (useActiveProfile && auth.activeChildProfile != null) {
        return auth.activeChildProfile!.backendToken;
      }
      return auth.sessionToken;
    },
  );
});

/// Saves binary downloads (ZIP export or DOCX monthly report) and presents
/// the native OS share/save sheet on mobile & desktop.
Future<String?> saveAndShareBytes({
  required Uint8List bytes,
  required String filename,
  required String mimeType,
  String? subject,
}) async {
  if (kIsWeb) {
    final file = XFile.fromData(bytes, name: filename, mimeType: mimeType);
    await SharePlus.instance.share(
      ShareParams(files: <XFile>[file], subject: subject),
    );
    return filename;
  }
  final dir = await getTemporaryDirectory();
  final safeName = filename.replaceAll(RegExp(r'[/\\]'), '_');
  final file = File('${dir.path}/$safeName');
  await file.writeAsBytes(bytes, flush: true);
  await SharePlus.instance.share(
    ShareParams(
      files: <XFile>[XFile(file.path, mimeType: mimeType, name: safeName)],
      subject: subject,
    ),
  );
  return file.path;
}
