import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'core/theme.dart';
import 'screens/app_shell.dart';
import 'screens/auth_screen.dart';
import 'state/app_state.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final appState = AppState();
  await appState.initialize();
  runApp(CuzdanKocuMobileApp(appState: appState));
}

class CuzdanKocuMobileApp extends StatefulWidget {
  const CuzdanKocuMobileApp({super.key, this.appState});

  final AppState? appState;

  @override
  State<CuzdanKocuMobileApp> createState() => _CuzdanKocuMobileAppState();
}

class _CuzdanKocuMobileAppState extends State<CuzdanKocuMobileApp> {
  late final AppState _state;
  bool _ownsState = false;

  @override
  void initState() {
    super.initState();
    if (widget.appState != null) {
      _state = widget.appState!;
    } else {
      _state = AppState();
      _ownsState = true;
      _state.initialize();
    }
  }

  @override
  void dispose() {
    if (_ownsState) {
      _state.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppStateScope(
      notifier: _state,
      child: AnimatedBuilder(
        animation: _state,
        builder: (context, _) {
          final theme = LedgerTheme.buildTheme(
            isDark: _state.themeMode == ThemeMode.dark,
            isKid: _state.isKid,
          );
          return MaterialApp(
            title: 'Cüzdan Koçu',
            debugShowCheckedModeBanner: false,
            theme: theme,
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
            home: _state.isInitializing
                ? const _SplashView()
                : _state.isAuthenticated
                    ? const AppShell()
                    : const AuthScreen(),
          );
        },
      ),
    );
  }
}

class _SplashView extends StatelessWidget {
  const _SplashView();

  @override
  Widget build(BuildContext context) {
    final palette = LedgerPalette.of(context);
    return Scaffold(
      backgroundColor: palette.background,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            CircularProgressIndicator(color: palette.primary),
            const SizedBox(height: 16),
            Text(
              'Cüzdan Koçu hazırlanıyor…',
              style: TextStyle(
                color: palette.mutedForeground,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
