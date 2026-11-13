import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_palette.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../account/account_screen.dart';
import '../account/memory_screen.dart';
import '../chat/chat_history_screen.dart';
import '../chat/chat_screen.dart';
import '../dashboard/dashboard_screen.dart';
import '../family/family_screen.dart';
import '../goals/goals_screen.dart';
import '../income_expense/income_expense_screen.dart';
import '../learn/learn_screen.dart';
import '../transactions/transactions_screen.dart';
import 'insights_sheet.dart';

/// Authenticated mobile shell — the navigation adaptation of the web sidebar.
///
/// Desktop sidebar (9 items) becomes a 5-destination bottom bar:
///   Panel · İşlemler · Hedefler · Koç · Menü
/// Secondary routes (Gelir/Gider, Zarflar, Dersler, Aile, Hesap, Bellek, geçmiş)
/// live in the "Menü" drawer — same information architecture, touch ordering.
///
/// Kid mode mirrors `KidModeProvider`'s label set:
///   Cüzdanım · Hareketler · Hedefim · Öğren · Koç · Profilim
class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _index = 0;
  int _unreadInsights = 0;

  @override
  void initState() {
    super.initState();
    _refreshInsightBadge();
  }

  Future<void> _refreshInsightBadge() async {
    try {
      final insights = await context.read<AppState>().api.requestJson(
            '/api/insights',
            fromJson: (j) => (j as List)
                .map((e) =>
                    ProactiveInsight.fromJson(Map<String, dynamic>.from(e)))
                .toList(),
          );
      if (mounted) {
        setState(() => _unreadInsights =
            insights.where((i) => !i.isDismissed).length);
      }
    } catch (_) {
      // Badge is best-effort; failures stay silent like the web bell.
    }
  }

  void _openTab(int index) => setState(() => _index = index);

  void _push(Widget screen) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final user = state.effectiveUser;
    final isKid = state.isKidMode;

    final destinations = isKid
        ? const [
            (Icons.wallet_outlined, 'Cüzdanım'),
            (Icons.swap_vert_rounded, 'Hareketler'),
            (Icons.flag_outlined, 'Hedefim'),
            (Icons.school_outlined, 'Öğren'),
            (Icons.chat_bubble_outline_rounded, 'Koç'),
            (Icons.person_outline_rounded, 'Profilim'),
          ]
        : const [
            (Icons.home_outlined, 'Panel'),
            (Icons.receipt_long_outlined, 'İşlemler'),
            (Icons.flag_outlined, 'Hedefler'),
            (Icons.chat_bubble_outline_rounded, 'Koç'),
            (Icons.menu_rounded, 'Menü'),
          ];

    // Screen per destination. Kid mode maps Profilim→Account; adult Menü opens
    // the drawer (handled in onDestinationSelected, never a body index).
    final screens = isKid
        ? const [
            DashboardScreen(),
            TransactionsScreen(),
            GoalsScreen(),
            LearnScreen(),
            ChatScreen(),
            AccountScreen(),
          ]
        : const [
            DashboardScreen(),
            TransactionsScreen(),
            GoalsScreen(),
            ChatScreen(),
            DashboardScreen(), // index 4 = Menü → never rendered
          ];

    final effectiveIndex =
        _index.clamp(0, screens.length - (isKid ? 1 : 2));

    return Scaffold(
      drawer: isKid ? null : _MenuDrawer(onNavigate: _push),
      body: SafeArea(
        child: Column(
          children: [
            _TopBar(
              user: user,
              isKid: isKid,
              unreadInsights: _unreadInsights,
              onBell: () async {
                await showModalBottomSheet(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => const InsightsSheet(),
                );
                _refreshInsightBadge();
              },
              onMenu: isKid
                  ? null
                  : () => Scaffold.of(context).openDrawer(),
            ),
            if (state.hasActiveChild)
              _ActiveChildBanner(
                name: state.activeProfile!.user.name,
                onExit: state.switchBackToParent,
              ),
            Expanded(
              child: IndexedStack(
                index: effectiveIndex,
                children: screens,
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: effectiveIndex,
        labelBehavior: isKid
            ? NavigationDestinationLabelBehavior.onlyShowSelected
            : NavigationDestinationLabelBehavior.alwaysShow,
        onDestinationSelected: (i) {
          if (!isKid && i == 4) {
            Scaffold.of(context).openDrawer();
            return;
          }
          _openTab(i);
        },
        destinations: [
          for (final (icon, label) in destinations)
            NavigationDestination(icon: Icon(icon), label: label),
        ],
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.user,
    required this.isKid,
    required this.unreadInsights,
    required this.onBell,
    required this.onMenu,
  });

  final AuthUser? user;
  final bool isKid;
  final int unreadInsights;
  final VoidCallback onBell;
  final VoidCallback? onMenu;

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteScope.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 8, 6),
      child: Row(
        children: [
          if (onMenu != null)
            IconButton(
              icon: const Icon(Icons.menu_rounded),
              onPressed: onMenu,
            )
          else
            const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isKid ? '🐷 Cüzdan Koçu' : 'Cüzdan Koçu',
                  style: TextStyle(
                    fontFamily: 'Afacad',
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: palette.foreground,
                    height: 1.05,
                  ),
                ),
                if (user != null)
                  Text(
                    isKid
                        ? 'Merhaba ${user!.name}!'
                        : 'Merhaba, ${user!.name}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: palette.mutedForeground,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
              ],
            ),
          ),
          IconButton(
            onPressed: onBell,
            icon: Badge(
              isLabelVisible: unreadInsights > 0,
              label: Text('$unreadInsights'),
              backgroundColor: palette.destructive,
              textColor: palette.destructiveForeground,
              child: const Icon(Icons.notifications_outlined),
            ),
          ),
        ],
      ),
    );
  }
}

class _ActiveChildBanner extends StatelessWidget {
  const _ActiveChildBanner({required this.name, required this.onExit});

  final String name;
  final VoidCallback onExit;

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteScope.of(context);
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: palette.accent.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: palette.accent.withValues(alpha: 0.6)),
      ),
      child: Row(
        children: [
          Icon(Icons.switch_account_rounded,
              size: 18, color: palette.accentForeground),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '$name profili görüntüleniyor',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: palette.accentForeground,
              ),
            ),
          ),
          TextButton(
            onPressed: onExit,
            style: TextButton.styleFrom(
              foregroundColor: palette.accentForeground,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              minimumSize: const Size(0, 32),
            ),
            child: const Text('Ebeveyne dön'),
          ),
        ],
      ),
    );
  }
}

/// Secondary navigation drawer — the rest of the sidebar's 9 routes.
class _MenuDrawer extends StatelessWidget {
  const _MenuDrawer({required this.onNavigate});

  final ValueChanged<Widget> onNavigate;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final palette = AppPaletteScope.of(context);
    final isParent = state.effectiveUser?.role == 'parent';

    final items = <(IconData, String, Widget)>[
      (Icons.trending_up_rounded, 'Gelir / Gider', const IncomeExpenseScreen()),
      (Icons.flag_outlined, 'Zarflar', const GoalsScreen(showEnvelopes: true)),
      (Icons.school_outlined, 'Dersler', const LearnScreen()),
      (Icons.history_rounded, 'Sohbet Geçmişi', const ChatHistoryScreen()),
      if (isParent)
        (Icons.family_restroom_outlined, 'Aile', const FamilyScreen()),
      (Icons.person_outline_rounded, 'Hesap', const AccountScreen()),
      (Icons.psychology_outlined, 'Bellek', const MemoryScreen()),
    ];

    return Drawer(
      backgroundColor: palette.background,
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(vertical: 8),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Cüzdan Koçu',
                    style: TextStyle(
                      fontFamily: 'Afacad',
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      color: palette.primary,
                    ),
                  ),
                  Text(
                    state.effectiveUser?.name ?? '',
                    style: TextStyle(
                      color: palette.mutedForeground,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            Divider(color: palette.border, height: 1),
            for (final (icon, label, screen) in items)
              ListTile(
                leading: Icon(icon, color: palette.primary),
                title: Text(
                  label,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                onTap: () {
                  Navigator.of(context).pop();
                  onNavigate(screen);
                },
              ),
            Divider(color: palette.border, height: 20),
            SwitchListTile(
              secondary: Icon(
                state.isDark ? Icons.dark_mode : Icons.light_mode,
                color: palette.accentForeground,
              ),
              title: const Text(
                'Karanlık tema',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              value: state.isDark,
              onChanged: (v) => state.setThemeMode(
                v ? ThemeMode.dark : ThemeMode.light,
              ),
            ),
            ListTile(
              leading: Icon(Icons.logout_rounded, color: palette.destructive),
              title: Text(
                'Çıkış yap',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: palette.destructive,
                ),
              ),
              onTap: () async {
                Navigator.of(context).pop();
                await state.logout();
              },
            ),
          ],
        ),
      ),
    );
  }
}
