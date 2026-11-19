/// App shell + router: mobile adaptation of the web's sidebar layout.
///
/// Web uses a 9-item sidebar; mobile uses a 5-tab bottom navigation bar
/// (P9 mobile-first) plus a "Daha" sheet for secondary destinations.
/// Kid mode mirrors the web's 6-item kid nav across the same slots.
library;

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'app_theme.dart';
import 'data/local_state.dart';
import 'data/session.dart';
import 'features/account/account_page.dart';
import 'features/account/memory_page.dart';
import 'features/auth/login_page.dart';
import 'features/auth/register_page.dart';
import 'features/chat/chat_page.dart';
import 'features/chat/chat_history_page.dart';
import 'features/dashboard/dashboard_page.dart';
import 'features/transactions/transactions_page.dart';
import 'features/family/family_page.dart';
import 'features/goals/envelopes_page.dart';
import 'features/goals/goals_page.dart';
import 'features/learn/learn_page.dart';
import 'features/income_expense/income_expense_page.dart';
import 'features/notifications/notification_bell.dart';
import 'shared/widgets.dart';

final rootNavigatorKey = GlobalKey<NavigatorState>();
final shellNavigatorKey = GlobalKey<NavigatorState>();

final appRouter = GoRouter(
  navigatorKey: rootNavigatorKey,
  initialLocation: '/dashboard',
  routes: [
    GoRoute(path: '/login', builder: (context, state) => const LoginPage()),
    GoRoute(
      path: '/register',
      builder: (context, state) => const RegisterPage(),
    ),
    ShellRoute(
      navigatorKey: shellNavigatorKey,
      builder: (context, state, child) => AppShell(child: child),
      routes: [
        GoRoute(
          path: '/dashboard',
          builder: (context, state) =>
              ProfileBoundPage(builder: (key) => DashboardPage(key: key)),
        ),
        GoRoute(
          path: '/transactions',
          builder: (context, state) =>
              ProfileBoundPage(builder: (key) => TransactionsPage(key: key)),
        ),
        GoRoute(
          path: '/income-expense',
          builder: (context, state) =>
              ProfileBoundPage(builder: (key) => IncomeExpensePage(key: key)),
        ),
        GoRoute(
          path: '/goals',
          builder: (context, state) {
            final params = state.uri.queryParameters;
            return ProfileBoundPage(
              builder: (key) => GoalsPage(
                key: key,
                initialGoalId: params['hedef'],
                initialTab: params['sekme'] == 'zarflar'
                    ? GoalsTab.envelopes
                    : GoalsTab.goals,
              ),
            );
          },
        ),
        GoRoute(
          path: '/envelopes',
          builder: (context, state) =>
              ProfileBoundPage(builder: (key) => EnvelopesPage(key: key)),
        ),
        GoRoute(
          path: '/chat',
          builder: (context, state) =>
              ProfileBoundPage(builder: (key) => ChatPage(key: key)),
        ),
        GoRoute(
          path: '/chat/history',
          builder: (context, state) =>
              ProfileBoundPage(builder: (key) => ChatHistoryPage(key: key)),
        ),
        GoRoute(
          path: '/learn',
          builder: (context, state) =>
              ProfileBoundPage(builder: (key) => LearnPage(key: key)),
        ),
        GoRoute(
          path: '/family',
          builder: (context, state) =>
              ProfileBoundPage(builder: (key) => FamilyPage(key: key)),
        ),
        GoRoute(
          path: '/account',
          builder: (context, state) =>
              ProfileBoundPage(builder: (key) => AccountPage(key: key)),
        ),
        GoRoute(
          path: '/account/memory',
          builder: (context, state) =>
              ProfileBoundPage(builder: (key) => MemoryPage(key: key)),
        ),
      ],
    ),
  ],
  redirect: (context, state) {
    final session = sessionReader(state);
    final loggedIn = session?.isLoggedIn ?? false;
    final loggingIn =
        state.matchedLocation == '/login' ||
        state.matchedLocation == '/register';
    if (!loggedIn && !loggingIn) return '/login';
    if (loggedIn && loggingIn) return '/dashboard';
    return null;
  },
);

/// Reads the session state without a WidgetRef (router redirect context).
SessionState? sessionReader(GoRouterState state) {
  // The provider container is attached in main.dart via ProviderScope;
  // redirects run inside the widget tree where ProviderScope is an ancestor,
  // so a manual container lookup is unnecessary. We use a simple global set
  // by the root widget below.
  return rootContainer?.read(sessionProvider);
}

ProviderContainer? rootContainer;

class CuzdanKocuApp extends ConsumerStatefulWidget {
  const CuzdanKocuApp({super.key});

  @override
  ConsumerState<CuzdanKocuApp> createState() => _CuzdanKocuAppState();
}

class _CuzdanKocuAppState extends ConsumerState<CuzdanKocuApp> {
  @override
  void initState() {
    super.initState();
    rootContainer = ProviderScope.containerOf(context, listen: false);
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    final themeState = ref.watch(themeModeProvider);
    final kid = session.isLoggedIn && session.isKid;

    // Do not redirect to login before secure storage has restored the session.
    if (session.restoring) {
      return const MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Scaffold(body: Center(child: CircularProgressIndicator())),
      );
    }

    return MaterialApp.router(
      title: 'Cüzdan Koçu',
      debugShowCheckedModeBanner: false,
      locale: const Locale('tr', 'TR'),
      supportedLocales: const [Locale('tr', 'TR')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: buildTheme(dark: false, kid: kid),
      darkTheme: buildTheme(dark: true, kid: kid),
      themeMode: themeState.mode,
      routerConfig: appRouter,
    );
  }
}

/// Recreate route state when changing the effective user. GoRouter's nested
/// navigator has a global key, so keying the navigator itself is not enough.
class ProfileBoundPage extends ConsumerWidget {
  const ProfileBoundPage({super.key, required this.builder});
  final Widget Function(Key key) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    if (!session.isLoggedIn) return const SizedBox.shrink();
    return builder(ValueKey(session.effectiveUser.id));
  }
}

/// The authenticated shell: top bar + active-profile banner + bottom nav.
class AppShell extends ConsumerWidget {
  final Widget child;
  const AppShell({super.key, required this.child});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    if (!session.isLoggedIn) return const SizedBox.shrink();
    final location = GoRouterState.of(context).matchedLocation;
    final kid = session.isKid;
    final scheme = Theme.of(context).colorScheme;

    final title = kid ? 'Mini Cüzdan' : 'Cüzdan Koçu';

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Icon(
              kid
                  ? Icons.savings_rounded
                  : Icons.account_balance_wallet_rounded,
              color: scheme.primary,
              size: 22,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
          ],
        ),
        actions: [
          NotificationBell(key: ValueKey('bell-${session.effectiveUser.id}')),
          IconButton(
            tooltip: 'Tema',
            onPressed: () => ref.read(themeModeProvider.notifier).toggle(),
            icon: Icon(
              dark(context, ref)
                  ? Icons.light_mode_outlined
                  : Icons.dark_mode_outlined,
            ),
          ),
          IconButton(
            tooltip: 'Profilim',
            onPressed: () => context.push('/account'),
            icon: CircleAvatar(
              radius: 15,
              backgroundColor: scheme.primary.withValues(alpha: 0.15),
              child: Text(
                initials(session.effectiveUser.name),
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: scheme.primary,
                ),
              ),
            ),
          ),
        ],
        bottom: session.hasActiveProfile ? const ActiveProfileStrip() : null,
      ),
      body: child,
      bottomNavigationBar: AppBottomNav(location: location, kid: kid),
    );
  }

  bool dark(BuildContext context, WidgetRef ref) =>
      ref.watch(themeModeProvider).mode == ThemeMode.dark;
}

String initials(String name) {
  final parts = name.trim().split(RegExp(r'\s+'));
  if (parts.isEmpty || parts.first.isEmpty) return '?';
  if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
  return (parts.first.substring(0, 1) + parts.last.substring(0, 1))
      .toUpperCase();
}

/// Banner shown when a parent is acting as a child profile.
class ActiveProfileStrip extends ConsumerWidget implements PreferredSizeWidget {
  const ActiveProfileStrip({super.key});

  @override
  Size get preferredSize => const Size.fromHeight(34);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final scheme = Theme.of(context).colorScheme;
    final child = session.activeProfileUser;
    if (child == null) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      color: scheme.primary.withValues(alpha: 0.1),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Row(
        children: [
          Icon(Icons.child_care_rounded, size: 16, color: scheme.primary),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              'Aile profili: ${child.name}',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: scheme.onSurface,
              ),
            ),
          ),
          TextButton(
            onPressed: () async {
              await ref.read(sessionProvider.notifier).clearActiveProfile();
              if (context.mounted) {
                showAppToast(context, 'Ebeveyn profiline dönüldü.');
                context.go('/dashboard');
              }
            },
            child: const Text('Dön'),
          ),
        ],
      ),
    );
  }
}

class _NavItem {
  final String label;
  final IconData icon;
  final String location;
  const _NavItem(this.label, this.icon, this.location);
}

class AppBottomNav extends ConsumerWidget {
  final String location;
  final bool kid;
  const AppBottomNav({super.key, required this.location, required this.kid});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = kid
        ? [
            const _NavItem('Cüzdanım', Icons.savings_rounded, '/dashboard'),
            const _NavItem(
              'Hareketler',
              Icons.receipt_long_rounded,
              '/transactions',
            ),
            const _NavItem('Hedefim', Icons.flag_rounded, '/goals'),
            const _NavItem('Öğren', Icons.school_rounded, '/learn'),
            const _NavItem('Koç', Icons.chat_bubble_rounded, '/chat'),
          ]
        : [
            const _NavItem('Panel', Icons.dashboard_rounded, '/dashboard'),
            const _NavItem(
              'İşlemler',
              Icons.receipt_long_rounded,
              '/transactions',
            ),
            const _NavItem('Sohbet', Icons.chat_bubble_rounded, '/chat'),
            const _NavItem('Hedefler', Icons.flag_rounded, '/goals'),
            const _NavItem('Daha', Icons.menu_rounded, ''),
          ];

    int selected = _selectedIndex(location, items);

    return NavigationBar(
      selectedIndex: selected.clamp(0, items.length - 1),
      onDestinationSelected: (index) {
        final item = items[index];
        if (item.location.isEmpty) {
          _openMoreSheet(context, ref);
          return;
        }
        context.go(item.location);
      },
      destinations: [
        for (final item in items)
          NavigationDestination(
            icon: Icon(item.icon),
            selectedIcon: Icon(item.icon),
            label: item.label,
          ),
      ],
    );
  }

  int _selectedIndex(String location, List<_NavItem> items) {
    for (final item in items) {
      if (item.location.isEmpty) continue;
      if (location == item.location ||
          (item.location == '/goals' && location.startsWith('/goals'))) {
        return items.indexOf(item);
      }
    }
    // Secondary destinations map to the closest tab.
    if (location.startsWith('/envelopes')) return 3;
    if (location.startsWith('/income-expense')) return 1;
    if (location.startsWith('/family') || location.startsWith('/account')) {
      return 4;
    }
    return 0;
  }

  void _openMoreSheet(BuildContext context, WidgetRef ref) {
    final session = ref.read(sessionProvider);
    final scheme = Theme.of(context).colorScheme;
    final role = session.effectiveUser.role;
    final isIndividual = role == 'individual';

    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) {
        return SafeArea(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                  child: Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: scheme.primary.withValues(alpha: 0.15),
                        child: Text(
                          initials(session.effectiveUser.name),
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: scheme.primary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              session.effectiveUser.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              roleLabel(session.effectiveUser.role),
                              style: TextStyle(
                                fontSize: 12,
                                color: scheme.onSurface.withValues(alpha: 0.6),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (session.effectiveUser.isDemo) const StampChip('Demo'),
                    ],
                  ),
                ),
                const Divider(),
                if (!isIndividual)
                  ListTile(
                    leading: const Icon(Icons.family_restroom_rounded),
                    title: const Text('Aile'),
                    subtitle: const Text('Profiller ve aile finans özeti'),
                    onTap: () {
                      Navigator.pop(sheetContext);
                      context.push('/family');
                    },
                  ),
                ListTile(
                  leading: const Icon(Icons.swap_vert_rounded),
                  title: const Text('Gelir/Gider'),
                  subtitle: const Text('Detay ve dağılım'),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    context.push('/income-expense');
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.mail_rounded),
                  title: const Text('Zarflar'),
                  subtitle: const Text('Aylık harcama sınırları'),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    context.push('/envelopes');
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.school_rounded),
                  title: const Text('Finans Okulu'),
                  subtitle: const Text('Dersler ve haftalık quiz'),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    context.push('/learn');
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.history_rounded),
                  title: const Text('Sohbet geçmişi'),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    context.push('/chat/history');
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.person_rounded),
                  title: const Text('Hesap'),
                  subtitle: const Text('Profil, hafıza, verilerim'),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    context.push('/account');
                  },
                ),
                const Divider(),
                ListTile(
                  leading: Icon(Icons.logout_rounded, color: scheme.error),
                  title: Text('Çıkış', style: TextStyle(color: scheme.error)),
                  onTap: () async {
                    Navigator.pop(sheetContext);
                    await ref.read(sessionProvider.notifier).logout();
                    if (context.mounted) context.go('/login');
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

String roleLabel(String role) {
  switch (role) {
    case 'parent':
      return 'Ebeveyn';
    case 'child':
      return 'Çocuk';
    default:
      return 'Bireysel';
  }
}
