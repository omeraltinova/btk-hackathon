// Root `MaterialApp` binding `AppStateScope`, Turkish localization, dynamic
// 4-mode theme (`Adult Light/Dark`, `KidLite Light/Dark`), and auth routing.

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'core/app_state.dart';
import 'core/theme.dart';
import 'screens/auth/login_screen.dart';
import 'screens/auth/register_screen.dart';
import 'screens/shell/app_shell.dart';

class CuzdanKocuApp extends StatefulWidget {
  const CuzdanKocuApp({super.key, required this.state});

  final AppState state;

  @override
  State<CuzdanKocuApp> createState() => _CuzdanKocuAppState();
}

class _CuzdanKocuAppState extends State<CuzdanKocuApp> {
  bool _showRegister = false;

  @override
  Widget build(BuildContext context) {
    return AppStateScope(
      state: widget.state,
      child: AnimatedBuilder(
        animation: widget.state,
        builder: (BuildContext context, _) {
          final isAuth = widget.state.isAuthenticated;
          if (isAuth && _showRegister) {
            _showRegister = false;
          }

          return MaterialApp(
            title: 'Cüzdan Koçu',
            debugShowCheckedModeBanner: false,
            locale: const Locale('tr', 'TR'),
            supportedLocales: const <Locale>[
              Locale('tr', 'TR'),
              Locale('en', 'US'),
            ],
            localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            theme: CuzdanTheme.build(
              isDark: widget.state.isDark,
              isKid: widget.state.isKidMode,
            ),
            home: isAuth
                ? const AppShell()
                : (_showRegister
                      ? RegisterScreen(
                          onBackToLogin: () =>
                              setState(() => _showRegister = false),
                        )
                      : LoginScreen(
                          onOpenRegister: () =>
                              setState(() => _showRegister = true),
                        )),
          );
        },
      ),
    );
  }
}
