import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:cuzdan_kocu/app/app_shell.dart';
import 'package:cuzdan_kocu/app/more_screen.dart';
import 'package:cuzdan_kocu/app/splash_screen.dart';
import 'package:cuzdan_kocu/core/auth/auth_controller.dart';
import 'package:cuzdan_kocu/features/account/presentation/account_screen.dart';
import 'package:cuzdan_kocu/features/account/presentation/memory_screen.dart';
import 'package:cuzdan_kocu/features/auth/presentation/login_screen.dart';
import 'package:cuzdan_kocu/features/auth/presentation/register_screen.dart';
import 'package:cuzdan_kocu/features/chat/presentation/chat_history_screen.dart';
import 'package:cuzdan_kocu/features/chat/presentation/chat_screen.dart';
import 'package:cuzdan_kocu/features/dashboard/presentation/dashboard_screen.dart';
import 'package:cuzdan_kocu/features/family/presentation/family_screen.dart';
import 'package:cuzdan_kocu/features/goals/presentation/goals_screen.dart';
import 'package:cuzdan_kocu/features/income_expense/presentation/income_expense_screen.dart';
import 'package:cuzdan_kocu/features/learn/presentation/learn_screen.dart';
import 'package:cuzdan_kocu/features/transactions/presentation/transactions_screen.dart';

/// Router with auth redirects. The shell keeps one branch per tab so each tab
/// keeps its own scroll position and state. Branch order is fixed:
/// 0 Panel, 1 İşlemler, 2 Hedefler, 3 Öğren, 4 Koç, 5 Daha.
final appRouterProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier<int>(0);
  ref.onDispose(refresh.dispose);
  ref.listen<AuthStatus>(
    authControllerProvider.select((state) => state.status),
    (previous, next) => refresh.value++,
  );

  final router = GoRouter(
    initialLocation: '/dashboard',
    refreshListenable: refresh,
    redirect: (context, state) {
      final auth = ref.read(authControllerProvider);
      final location = state.matchedLocation;
      final isAuthPage = location == '/login' || location == '/register';

      if (auth.status == AuthStatus.unknown) {
        return location == '/splash' ? null : '/splash';
      }
      if (!auth.isAuthenticated) {
        return isAuthPage ? null : '/login';
      }
      if (isAuthPage || location == '/splash') return '/dashboard';
      return null;
    },
    routes: <RouteBase>[
      GoRoute(path: '/splash', builder: (context, state) => const SplashScreen()),
      GoRoute(path: '/login', builder: (context, state) => const LoginScreen()),
      GoRoute(path: '/register', builder: (context, state) => const RegisterScreen()),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) => AppShell(navigationShell: navigationShell),
        branches: <StatefulShellBranch>[
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(path: '/dashboard', builder: (context, state) => const DashboardScreen()),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/transactions',
                builder: (context, state) => const TransactionsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/goals',
                builder: (context, state) => GoalsScreen(
                  initialTab: state.uri.queryParameters['sekme'],
                  selectedGoalId: state.uri.queryParameters['hedef'],
                  selectedEnvelopeSlug: state.uri.queryParameters['zarf'],
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(path: '/learn', builder: (context, state) => const LearnScreen()),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(path: '/chat', builder: (context, state) => const ChatScreen()),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(path: '/more', builder: (context, state) => const MoreScreen()),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/income-expense',
        builder: (context, state) => const IncomeExpenseScreen(),
      ),
      GoRoute(path: '/family', builder: (context, state) => const FamilyScreen()),
      GoRoute(path: '/account', builder: (context, state) => const AccountScreen()),
      GoRoute(path: '/account/memory', builder: (context, state) => const MemoryScreen()),
      GoRoute(path: '/chat/history', builder: (context, state) => const ChatHistoryScreen()),
    ],
    errorBuilder: (context, state) => Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Aradığın sayfa bulunamadı.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
      ),
    ),
  );
  ref.onDispose(router.dispose);
  return router;
});
