import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';

import 'core/network/api_client.dart';
import 'core/storage/session_store.dart';
import 'features/account/account_screen.dart';
import 'features/account/memory_screen.dart';
import 'features/analytics/income_expense_screen.dart';
import 'features/auth/login_screen.dart';
import 'features/chat/chat_history_screen.dart';
import 'features/chat/chat_screen.dart';
import 'features/dashboard/dashboard_screen.dart';
import 'features/family/family_screen.dart';
import 'features/goals/goals_screen.dart';
import 'features/learn/learn_screen.dart';
import 'features/transactions/transactions_screen.dart';
import 'state/app_state.dart';
import 'theme/ledger_tokens.dart';
import 'widgets/common/app_scaffold.dart';

class CuzdanKocuApp extends StatelessWidget {
  const CuzdanKocuApp({
    super.key,
    required this.store,
    this.apiClient,
    this.loadGoogleFonts = true,
  });

  final SessionStore store;
  final ApiClient? apiClient;
  final bool loadGoogleFonts;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<AppState>(
      create: (_) {
        final state = AppState(store, apiClient: apiClient);
        if (state.isAuthenticated) {
          state.refreshCurrentSessionUser();
          state.loadInsights();
        }
        return state;
      },
      child: _CuzdanKocuMaterialShell(loadGoogleFonts: loadGoogleFonts),
    );
  }
}

class _CuzdanKocuMaterialShell extends StatelessWidget {
  const _CuzdanKocuMaterialShell({required this.loadGoogleFonts});

  final bool loadGoogleFonts;

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final isKid = appState.isKidMode;

    return MaterialApp(
      title: 'Cüzdan Koçu',
      debugShowCheckedModeBanner: false,
      themeMode: appState.themeMode,
      theme: buildLedgerTheme(
        isDark: false,
        isKid: isKid,
        loadGoogleFonts: loadGoogleFonts,
      ),
      darkTheme: buildLedgerTheme(
        isDark: true,
        isKid: isKid,
        loadGoogleFonts: loadGoogleFonts,
      ),
      locale: const Locale('tr', 'TR'),
      supportedLocales: const [
        Locale('tr', 'TR'),
        Locale('en', 'US'),
      ],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: appState.isAuthenticated
          ? AppScaffold(child: _screenForRoute(appState.currentRoute))
          : const LoginScreen(),
    );
  }

  Widget _screenForRoute(AppRoute route) {
    return switch (route) {
      AppRoute.dashboard => const DashboardScreen(),
      AppRoute.transactions => const TransactionsScreen(),
      AppRoute.incomeExpense => const IncomeExpenseScreen(),
      AppRoute.goals => const GoalsScreen(),
      AppRoute.learn => const LearnScreen(),
      AppRoute.chat => const ChatScreen(),
      AppRoute.chatHistory => const ChatHistoryScreen(),
      AppRoute.family => const FamilyScreen(),
      AppRoute.account => const AccountScreen(),
      AppRoute.memory => const MemoryScreen(),
    };
  }
}
