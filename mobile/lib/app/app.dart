import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:cuzdan_kocu/app/router.dart';
import 'package:cuzdan_kocu/core/auth/kid_mode.dart';
import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/core/theme/app_theme.dart';
import 'package:cuzdan_kocu/core/theme/theme_mode_controller.dart';

class CuzdanKocuApp extends ConsumerWidget {
  const CuzdanKocuApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);
    final themeMode = ref.watch(themeModeProvider);
    final isKid = ref.watch(isKidModeProvider);

    return MaterialApp.router(
      title: 'Cüzdan Koçu',
      debugShowCheckedModeBanner: false,
      routerConfig: router,
      locale: const Locale('tr', 'TR'),
      supportedLocales: const <Locale>[Locale('tr', 'TR'), Locale('en', 'US')],
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: buildAppTheme(AppPalette.select(brightness: Brightness.light, isKid: isKid)),
      darkTheme: buildAppTheme(AppPalette.select(brightness: Brightness.dark, isKid: isKid)),
      themeMode: themeMode,
      builder: (context, child) {
        // Keep text scaling sane on very large accessibility settings.
        final scaler = MediaQuery.textScalerOf(context).clamp(
          minScaleFactor: 0.9,
          maxScaleFactor: kIsWeb ? 1.2 : 1.3,
        );
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: scaler),
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
  }
}
