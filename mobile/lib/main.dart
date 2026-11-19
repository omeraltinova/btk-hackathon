import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/theme.dart';
import 'core/auth_store.dart';
import 'core/app_state.dart';
import 'screens/shell.dart';
import 'screens/login_screen.dart';
import 'widgets/ledger.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('tr_TR');
  final prefs = await SharedPreferences.getInstance();
  final secure = const FlutterSecureStorage();
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthStore(secure, prefs)),
        ChangeNotifierProvider(create: (_) => AppState(prefs)),
      ],
      child: const CuzdanKocuApp(),
    ),
  );
}

class CuzdanKocuApp extends StatelessWidget {
  const CuzdanKocuApp({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthStore>();
    final kid = auth.ready && auth.isLoggedIn && auth.isKid;
    final mode = auth.themeMode;

    ThemeData adultLight = adultLightTheme();
    ThemeData adultDark = adultDarkTheme();
    ThemeData kidL = kidLightTheme();
    ThemeData kidD = kidDarkTheme();

    ThemeData light = kid ? kidL : adultLight;
    ThemeData dark = kid ? kidD : adultDark;
    ThemeMode themeMode = ThemeMode.system;
    if (mode == 'light') themeMode = ThemeMode.light;
    if (mode == 'dark') themeMode = ThemeMode.dark;

    // Attach kid marker for ledger widgets.
    light = light.copyWith(extensions: [KidThemeMarker(isKid: kid)]);
    dark = dark.copyWith(extensions: [KidThemeMarker(isKid: kid)]);

    return MaterialApp(
      title: 'Cüzdan Koçu',
      debugShowCheckedModeBanner: false,
      locale: const Locale('tr'),
      supportedLocales: const [Locale('tr'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: light,
      darkTheme: dark,
      themeMode: themeMode,
      home: _GateReady(auth: auth),
    );
  }
}

class _GateReady extends StatelessWidget {
  const _GateReady({required this.auth});
  final AuthStore auth;

  @override
  Widget build(BuildContext context) {
    if (!auth.ready) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (!auth.isLoggedIn) return const LoginScreen();
    return const ShellScreen();
  }
}
