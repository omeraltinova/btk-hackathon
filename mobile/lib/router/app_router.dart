import 'package:cuzdan_kocu/core/theme/app_colors.dart';
import 'package:cuzdan_kocu/core/widgets/app_shell.dart';
import 'package:cuzdan_kocu/core/widgets/ledger_surfaces.dart';
import 'package:cuzdan_kocu/core/widgets/wallet_logo.dart';
import 'package:cuzdan_kocu/features/account/account_screen.dart';
import 'package:cuzdan_kocu/features/account/memory_screen.dart';
import 'package:cuzdan_kocu/features/auth/login_screen.dart';
import 'package:cuzdan_kocu/features/auth/register_screen.dart';
import 'package:cuzdan_kocu/features/chat/chat_history_screen.dart';
import 'package:cuzdan_kocu/features/chat/chat_screen.dart';
import 'package:cuzdan_kocu/features/dashboard/dashboard_screen.dart';
import 'package:cuzdan_kocu/features/family/family_screen.dart';
import 'package:cuzdan_kocu/features/goals/goals_screen.dart';
import 'package:cuzdan_kocu/features/income_expense/income_expense_screen.dart';
import 'package:cuzdan_kocu/features/learn/learn_screen.dart';
import 'package:cuzdan_kocu/features/transactions/transactions_screen.dart';
import 'package:cuzdan_kocu/state/auth_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class _RouterAuthListenable extends ChangeNotifier {
  void bump() => notifyListeners();
}

final GlobalKey<NavigatorState> _rootNavigatorKey = GlobalKey<NavigatorState>(
  debugLabel: 'root',
);
final GlobalKey<NavigatorState> _shellNavigatorKey = GlobalKey<NavigatorState>(
  debugLabel: 'shell',
);

/// Full app GoRouter with authentication guard, persistent Ledger AppShell,
/// and 100% web legacy redirect compatibility.
final appRouterProvider = Provider<GoRouter>((ref) {
  final listenable = _RouterAuthListenable();
  ref.onDispose(listenable.dispose);

  ref.listen<bool>(
    authProvider.select((s) => s.isInitialized),
    (_, _) => listenable.bump(),
  );
  ref.listen<bool>(
    authProvider.select((s) => s.isAuthenticated),
    (_, _) => listenable.bump(),
  );

  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: '/dashboard',
    refreshListenable: listenable,
    redirect: (context, state) {
      final auth = ref.read(authProvider);
      final path = state.uri.path;
      final isSplash = path == '/splash';
      final isPublicAuth = path == '/login' || path == '/register';

      if (!auth.isInitialized) {
        return isSplash ? null : '/splash';
      }

      if (!auth.isAuthenticated) {
        if (isPublicAuth) return null;
        if (isSplash || path == '/') return '/login';
        final target = state.uri.toString();
        return '/login?callbackUrl=${Uri.encodeComponent(target)}';
      }

      if (isSplash || isPublicAuth) {
        final callback = state.uri.queryParameters['callbackUrl'];
        if (callback != null &&
            callback.startsWith('/') &&
            !callback.startsWith('//') &&
            callback != '/login' &&
            callback != '/register' &&
            callback != '/splash') {
          return callback;
        }
        return '/dashboard';
      }

      return null;
    },
    routes: <RouteBase>[
      GoRoute(
        path: '/splash',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const _SplashScreen(),
      ),
      GoRoute(
        path: '/login',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) =>
            LoginScreen(callbackUrl: state.uri.queryParameters['callbackUrl']),
      ),
      GoRoute(
        path: '/register',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const RegisterScreen(),
      ),

      // Root & legacy web redirects
      GoRoute(path: '/', redirect: (_, _) => '/dashboard'),
      GoRoute(path: '/receipts', redirect: (_, _) => '/transactions?mod=fis'),
      GoRoute(
        path: '/dashboard/transactions',
        redirect: (_, _) => '/transactions',
      ),
      GoRoute(
        path: '/dashboard/recurring',
        redirect: (_, _) => '/transactions?mod=tekrarlayan',
      ),
      GoRoute(
        path: '/dashboard/income-expense',
        redirect: (_, _) => '/income-expense',
      ),
      GoRoute(path: '/dashboard/goals', redirect: (_, _) => '/goals'),
      GoRoute(
        path: '/dashboard/envelopes',
        redirect: (_, _) => '/goals?sekme=zarflar',
      ),
      GoRoute(
        path: '/dashboard/goals/envelopes',
        redirect: (_, _) => '/goals?sekme=zarflar',
      ),
      GoRoute(
        path: '/dashboard/goals/envelopes/:slug',
        redirect: (_, state) {
          final slug = state.pathParameters['slug'] ?? '';
          return '/goals?sekme=zarflar&zarf=${Uri.encodeComponent(slug)}';
        },
      ),
      GoRoute(
        path: '/dashboard/envelopes/:slug',
        redirect: (_, state) {
          final slug = state.pathParameters['slug'] ?? '';
          return '/goals?sekme=zarflar&zarf=${Uri.encodeComponent(slug)}';
        },
      ),
      GoRoute(
        path: '/dashboard/goals/:goalId',
        redirect: (_, state) {
          final goalId = state.pathParameters['goalId'] ?? '';
          return '/goals?hedef=${Uri.encodeComponent(goalId)}';
        },
      ),

      // Authenticated App Shell
      ShellRoute(
        navigatorKey: _shellNavigatorKey,
        builder: (context, state, child) =>
            AppShell(currentUri: state.uri, child: child),
        routes: <RouteBase>[
          GoRoute(
            path: '/dashboard',
            pageBuilder: (context, state) =>
                const NoTransitionPage<void>(child: DashboardScreen()),
          ),
          GoRoute(
            path: '/transactions',
            pageBuilder: (context, state) => NoTransitionPage<void>(
              child: TransactionsScreen(
                initialMode: state.uri.queryParameters['mod'],
              ),
            ),
          ),
          GoRoute(
            path: '/income-expense',
            pageBuilder: (context, state) =>
                const NoTransitionPage<void>(child: IncomeExpenseScreen()),
          ),
          GoRoute(
            path: '/goals',
            pageBuilder: (context, state) {
              final sekme = state.uri.queryParameters['sekme'];
              final zarf = state.uri.queryParameters['zarf'];
              final hedef = state.uri.queryParameters['hedef'];
              final surface =
                  (sekme == 'zarflar' || (zarf != null && zarf.isNotEmpty))
                  ? 'envelopes'
                  : 'goals';
              return NoTransitionPage<void>(
                child: GoalsScreen(
                  initialSurface: surface,
                  initialGoalId: hedef,
                  initialEnvelopeSlug: zarf,
                ),
              );
            },
          ),
          GoRoute(
            path: '/learn',
            pageBuilder: (context, state) =>
                const NoTransitionPage<void>(child: LearnScreen()),
          ),
          GoRoute(
            path: '/chat',
            pageBuilder: (context, state) =>
                const NoTransitionPage<void>(child: ChatScreen()),
          ),
          GoRoute(
            path: '/chat/history',
            pageBuilder: (context, state) =>
                const NoTransitionPage<void>(child: ChatHistoryScreen()),
          ),
          GoRoute(
            path: '/family',
            pageBuilder: (context, state) =>
                const NoTransitionPage<void>(child: FamilyScreen()),
          ),
          GoRoute(
            path: '/account',
            pageBuilder: (context, state) =>
                const NoTransitionPage<void>(child: AccountScreen()),
          ),
          GoRoute(
            path: '/account/memory',
            pageBuilder: (context, state) =>
                const NoTransitionPage<void>(child: MemoryScreen()),
          ),
        ],
      ),
    ],
  );
});

class _SplashScreen extends StatelessWidget {
  const _SplashScreen();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      body: LedgerScaffoldBackground(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const WalletLogo(size: 72),
              const SizedBox(height: 16),
              Text(
                'Cüzdan Koçu',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: c.primary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
