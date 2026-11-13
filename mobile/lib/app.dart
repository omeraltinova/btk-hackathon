import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';

import 'core/theme/app_palette.dart';
import 'core/theme/app_theme.dart';
import 'screens/auth/login_screen.dart';
import 'screens/shell/app_shell.dart';
import 'screens/splash_screen.dart';
import 'state/app_state.dart';

class CuzdanKocuApp extends StatelessWidget {
  const CuzdanKocuApp({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final palette = AppPalette.resolve(
      dark: state.isDark,
      kid: state.isKidMode,
    );

    return AppPaletteScope(
      palette: palette,
      child: MaterialApp(
        title: 'Cüzdan Koçu',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.build(palette),
        // Web defaults to explicit light (no system default); mobile keeps the
        // same contract — dark is a deliberate user toggle.
        themeMode: state.themeMode == ThemeMode.dark
            ? ThemeMode.dark
            : ThemeMode.light,
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: const [Locale('tr', 'TR'), Locale('en')],
        locale: const Locale('tr', 'TR'),
        home: !state.bootstrapped
            ? const SplashScreen()
            : state.isLoggedIn
                ? const AppShell()
                : const LoginScreen(),
      ),
    );
  }
}
