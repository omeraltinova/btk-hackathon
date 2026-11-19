import 'package:cuzdan_kocu/core/theme/app_theme.dart';
import 'package:cuzdan_kocu/router/app_router.dart';
import 'package:cuzdan_kocu/state/auth_controller.dart';
import 'package:cuzdan_kocu/state/core_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Root MaterialApp.router configuring Turkish localization, reactive
/// Adult / Kid-Lite Household Ledger themes, and auth bootstrap.
class CuzdanKocuApp extends ConsumerStatefulWidget {
  const CuzdanKocuApp({super.key});

  @override
  ConsumerState<CuzdanKocuApp> createState() => _CuzdanKocuAppState();
}

class _CuzdanKocuAppState extends ConsumerState<CuzdanKocuApp> {
  @override
  void initState() {
    super.initState();
    Future<void>.microtask(() {
      ref.read(authProvider.notifier).initialize();
    });
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = ref.watch(themeModeProvider);
    final isKid = ref.watch(isKidModeProvider);
    final router = ref.watch(appRouterProvider);

    return MaterialApp.router(
      title: isKid ? 'Mini Cüzdan' : 'Cüzdan Koçu',
      debugShowCheckedModeBanner: false,
      locale: const Locale('tr', 'TR'),
      supportedLocales: const <Locale>[Locale('tr', 'TR'), Locale('en', 'US')],
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: buildCuzdanTheme(brightness: Brightness.light, isKid: isKid),
      darkTheme: buildCuzdanTheme(brightness: Brightness.dark, isKid: isKid),
      themeMode: themeMode,
      routerConfig: router,
    );
  }
}
