import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/theme/app_theme.dart';
import 'providers/providers.dart';
import 'router.dart';

/// Cüzdan Koçu — mobil istemci.
///
/// Warm-ledger design adapted for touch: same palette as the web client,
/// bottom navigation + drawer instead of the desktop sidebar.
class CuzdanKocuApp extends ConsumerWidget {
  const CuzdanKocuApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeMode mode = ref.watch(resolvedThemeModeProvider);
    return MaterialApp.router(
      title: 'Cüzdan Koçu',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: mode,
      routerConfig: ref.watch(routerProvider),
      scrollBehavior: const MaterialScrollBehavior().copyWith(
        dragDevices: {PointerDeviceKind.touch, PointerDeviceKind.mouse},
      ),
    );
  }
}
