import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';

import 'core/app_state.dart';
import 'core/auth_store.dart';
import 'core/theme.dart';
import 'screens/login_screen.dart';
import 'screens/shell.dart';

/// Cüzdan Koçu — Flutter mobile app.
///
/// Same FastAPI backend as the web app; all web features ported with a
/// mobile-adapted layout (bottom navigation, bottom sheets, thumb-first
/// composer). All user-facing text is Turkish.
void main() {
  runApp(const CuzdanKocuApp());
}

class CuzdanKocuApp extends StatefulWidget {
  const CuzdanKocuApp({super.key});

  @override
  State<CuzdanKocuApp> createState() => _CuzdanKocuAppState();
}

class _CuzdanKocuAppState extends State<CuzdanKocuApp> {
  late final AuthStore _auth;
  late final AppState _appState;

  @override
  void initState() {
    super.initState();
    _auth = AuthStore();
    _appState = AppState();
    _auth.init();
    _appState.init();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: _auth),
        ChangeNotifierProvider.value(value: _appState),
      ],
      child: Consumer2<AuthStore, AppState>(
        builder: (context, auth, appState, _) {
          final kid = auth.isKid;
          final light =
              kid ? buildKidTheme(dark: false) : buildLightTheme();
          final dark =
              kid ? buildKidTheme(dark: true) : buildDarkTheme();
          return MaterialApp(
            title: kid ? 'Mini Cüzdan' : 'Cüzdan Koçu',
            debugShowCheckedModeBanner: false,
            locale: const Locale('tr'),
            supportedLocales: const [Locale('tr'), Locale('en')],
            localizationsDelegates:
                GlobalMaterialLocalizations.delegates,
            theme: light,
            darkTheme: dark,
            themeMode:
                appState.dark ? ThemeMode.dark : ThemeMode.light,
            home: !auth.ready
                ? Scaffold(
                    body: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.wallet_outlined,
                            size: 48,
                            color: light.colorScheme.primary,
                          ),
                          const SizedBox(height: 12),
                          const Text('Cüzdan Koçu açılıyor…'),
                        ],
                      ),
                    ),
                  )
                : auth.signedIn
                    ? const ShellScreen()
                    : const LoginScreen(),
          );
        },
      ),
    );
  }
}
