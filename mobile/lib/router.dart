import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'features/account/account_screen.dart';
import 'features/account/memory_screen.dart';
import 'features/auth/login_screen.dart';
import 'features/auth/register_screen.dart';
import 'features/chat/chat_history_screen.dart';
import 'features/chat/chat_screen.dart';
import 'features/dashboard/dashboard_screen.dart';
import 'features/family/family_screen.dart';
import 'features/goals/envelopes_screen.dart';
import 'features/goals/goals_screen.dart';
import 'features/income_expense/income_expense_screen.dart';
import 'features/learn/learn_screen.dart';
import 'features/receipts/receipts_screen.dart';
import 'features/shell/app_shell.dart';
import 'features/transactions/transactions_screen.dart';
import 'providers/providers.dart';

final Provider<GoRouter> routerProvider = Provider<GoRouter>((ref) {
  // Re-run redirects whenever the session state changes (login, logout,
  // family switch). Without this, a cold start while logged out would land
  // on /dashboard while the session was still loading.
  final ValueNotifier<int> refresh = ValueNotifier<int>(0);
  ref.listen<AsyncValue<SessionState>>(sessionProvider, (_, _) => refresh.value++);
  ref.onDispose(refresh.dispose);

  return GoRouter(
    initialLocation: '/dashboard',
    refreshListenable: refresh,
    redirect: (BuildContext context, GoRouterState state) {
      final SessionState? session = ref.read(sessionProvider).valueOrNull;
      final bool authed = session?.isAuthenticated ?? false;
      final bool onAuth = state.matchedLocation == '/login' ||
          state.matchedLocation == '/register';
      if (session == null) return null; // still loading
      if (!authed && !onAuth) return '/login';
      if (authed && onAuth) return '/dashboard';
      return null;
    },
    routes: <RouteBase>[
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      GoRoute(path: '/register', builder: (_, _) => const RegisterScreen()),
      ShellRoute(
        builder: (BuildContext context, GoRouterState state, Widget child) =>
            AppShell(child: child),
        routes: <RouteBase>[
          GoRoute(path: '/dashboard', builder: (_, _) => const DashboardScreen()),
          GoRoute(path: '/transactions', builder: (_, _) => const TransactionsScreen()),
          GoRoute(path: '/income-expense', builder: (_, _) => const IncomeExpenseScreen()),
          GoRoute(path: '/goals', builder: (_, _) => const GoalsScreen()),
          GoRoute(path: '/envelopes', builder: (_, _) => const EnvelopesScreen()),
          GoRoute(path: '/learn', builder: (_, _) => const LearnScreen()),
          GoRoute(path: '/chat', builder: (_, GoRouterState state) {
            final String? conversationId = state.uri.queryParameters['sohbet'];
            return ChatScreen(initialConversationId: conversationId);
          }),
          GoRoute(path: '/chat/history', builder: (_, _) => const ChatHistoryScreen()),
          GoRoute(path: '/family', builder: (_, _) => const FamilyScreen()),
          GoRoute(path: '/account', builder: (_, _) => const AccountScreen()),
          GoRoute(path: '/account/memory', builder: (_, _) => const MemoryScreen()),
          GoRoute(path: '/receipts', builder: (_, _) => const ReceiptsScreen()),
        ],
      ),
    ],
  );
});
