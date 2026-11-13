import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';

import 'core/theme/app_palette.dart';
import 'core/theme/app_theme.dart';
import 'screens/auth/login_screen.dart';
import 'screens/shell/app_shell.dart';
import 'screens/splash_screen.dart';
import 'state/app_state.dart';

final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();
final GlobalKey<ScaffoldMessengerState> appMessengerKey =
    GlobalKey<ScaffoldMessengerState>();

class CuzdanKocuApp extends StatefulWidget {
  const CuzdanKocuApp({
    super.key,
    required this.state,
    required this.refreshBus,
  });

  final AppState state;
  final RefreshBus refreshBus;

  @override
  State<CuzdanKocuApp> createState() => _CuzdanKocuAppState();
}

class _CuzdanKocuAppState extends State<CuzdanKocuApp> {
  @override
  void initState() {
    super.initState();
    widget.state.bootstrap();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<AppState>.value(value: widget.state),
        ChangeNotifierProvider<RefreshBus>.value(value: widget.refreshBus),
      ],
      child: Consumer<AppState>(
        builder: (context, state, _) {
          final palette = state.isKid
              ? (state.isDark ? AppPalette.kidDark : AppPalette.kidLight)
              : (state.isDark ? AppPalette.dark : AppPalette.light);
          return MaterialApp(
            title: state.isKid ? 'Mini Cüzdan' : 'Cüzdan Koçu',
            debugShowCheckedModeBanner: false,
            navigatorKey: appNavigatorKey,
            scaffoldMessengerKey: appMessengerKey,
            theme: AppTheme.build(palette),
            locale: const Locale('tr', 'TR'),
            supportedLocales: const [Locale('tr', 'TR'), Locale('en', 'US')],
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            themeMode: ThemeMode.light,
            home: const AppGate(),
          );
        },
      ),
    );
  }
}

class AppGate extends StatelessWidget {
  const AppGate({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    if (!state.booted) return const SplashScreen();
    if (!state.isLoggedIn) return const LoginScreen();
    return const AppShell();
  }
}
