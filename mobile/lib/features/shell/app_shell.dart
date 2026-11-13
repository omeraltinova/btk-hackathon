import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/format/tr_format.dart';
import '../../core/theme/app_colors.dart';
import '../../data/models/user.dart';
import '../../providers/providers.dart';
import '../../widgets/common.dart';
import '../notifications/notification_bell.dart';

/// Mobile navigation model — the web sidebar's 9 items become a 4-tab bottom
/// bar + "Daha" drawer. Kid mode swaps in the simplified item set.
class NavItem {
  const NavItem(this.label, this.icon, this.location);

  final String label;
  final IconData icon;
  final String location;
}

const List<NavItem> kParentNav = [
  NavItem('Panel', Icons.dashboard_outlined, '/dashboard'),
  NavItem('İşlemler', Icons.receipt_long_outlined, '/transactions'),
  NavItem('Sohbet', Icons.chat_bubble_outline, '/chat'),
  NavItem('Fişlerim', Icons.photo_camera_outlined, '/receipts'),
];

const List<NavItem> kKidNav = [
  NavItem('Cüzdanım', Icons.savings_outlined, '/dashboard'),
  NavItem('Hareketler', Icons.receipt_long_outlined, '/transactions'),
  NavItem('Koç', Icons.auto_awesome_outlined, '/chat'),
];

/// Extra destinations surfaced in the "Daha" drawer.
const List<NavItem> kMoreNav = [
  NavItem('Gelir/Gider', Icons.stacked_line_chart, '/income-expense'),
  NavItem('Hedefler', Icons.flag_outlined, '/goals'),
  NavItem('Zarflar', Icons.mail_outline, '/envelopes'),
  NavItem('Dersler', Icons.menu_book_outlined, '/learn'),
  NavItem('Sohbet Geçmişi', Icons.history, '/chat/history'),
  NavItem('Aile', Icons.group_outlined, '/family'),
  NavItem('Hesap', Icons.person_outline, '/account'),
];

const List<NavItem> kKidMoreNav = [
  NavItem('Hedefim', Icons.flag_outlined, '/goals'),
  NavItem('Öğren', Icons.menu_book_outlined, '/learn'),
  NavItem('Profilim', Icons.person_outline, '/account'),
];

class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final SessionState? session = ref.watch(sessionProvider).valueOrNull;
    final bool isKid = ref.watch(kidModeProvider);
    final String location = GoRouterState.of(context).matchedLocation;
    final LedgerPalette p = context.palette;

    final List<NavItem> tabs = isKid ? kKidNav : kParentNav;
    final List<NavItem> more = isKid ? kKidMoreNav : kMoreNav
        .where((item) => !(session?.baseUser?.role == 'individual' && item.location == '/family'))
        .toList();

    final int index = tabs.indexWhere((item) => location.startsWith(item.location));
    final bool showBottomBar = index >= 0;

    return Scaffold(
      appBar: _buildAppBar(context, ref, location, isKid, session),
      drawer: AppDrawer(moreItems: more, isKid: isKid),
      body: child,
      bottomNavigationBar: showBottomBar
          ? NavigationBar(
              selectedIndex: index,
              onDestinationSelected: (int i) => context.go(tabs[i].location),
              destinations: [
                for (final NavItem item in tabs)
                  NavigationDestination(
                    icon: Icon(item.icon),
                    selectedIcon: Icon(item.icon, fill: 1),
                    label: item.label,
                  ),
              ],
            )
          : null,
      floatingActionButton: location == '/transactions' || location == '/receipts'
          ? null
          : (location == '/dashboard' && !isKid ? null : null),
      backgroundColor: p.background,
    );
  }

  PreferredSizeWidget _buildAppBar(
    BuildContext context,
    WidgetRef ref,
    String location,
    bool isKid,
    SessionState? session,
  ) {
    final LedgerPalette p = context.palette;
    final AuthUser? user = session?.effectiveUser;
    final String title = switch (location) {
      '/dashboard' => isKid ? 'Cüzdanım' : 'Panel',
      '/transactions' => isKid ? 'Hareketler' : 'İşlemler',
      '/income-expense' => 'Gelir/Gider',
      '/goals' => isKid ? 'Hedefim' : 'Hedefler',
      '/envelopes' => 'Zarflar',
      '/learn' => isKid ? 'Öğren' : 'Dersler',
      '/chat' => isKid ? 'Koç' : 'Sohbet',
      '/chat/history' => 'Sohbet Geçmişi',
      '/family' => 'Aile',
      '/account' => isKid ? 'Profilim' : 'Hesap',
      '/account/memory' => 'Koç Hafızası',
      '/receipts' => 'Fişlerim',
      _ => 'Cüzdan Koçu',
    };

    return AppBar(
      title: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: p.primary,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(12),
                topRight: Radius.circular(12),
                bottomLeft: Radius.circular(12),
                bottomRight: Radius.circular(7),
              ),
              border: Border.all(color: p.primary.withValues(alpha: 0.4)),
            ),
            child: Icon(Icons.account_balance_wallet, size: 18, color: p.onPrimary),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              title,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: p.foreground,
                fontSize: 18,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.2,
              ),
            ),
          ),
        ],
      ),
      actions: [
        const NotificationBell(),
        IconButton(
          tooltip: 'Tema değiştir',
          onPressed: () => ref.read(themePrefProvider.notifier).toggle(),
          icon: Icon(
            Theme.of(context).brightness == Brightness.dark
                ? Icons.light_mode_outlined
                : Icons.dark_mode_outlined,
          ),
        ),
        if (user != null)
          Builder(
            builder: (BuildContext innerContext) => IconButton(
              tooltip: 'Menü',
              icon: const Icon(Icons.more_vert),
              onPressed: () => Scaffold.of(innerContext).openDrawer(),
            ),
          ),
        SizedBox(width: MediaQuery.paddingOf(context).right + 4),
      ],
    );
  }
}

/// "Daha" drawer with the remaining destinations + profile + logout.
class AppDrawer extends ConsumerWidget {
  const AppDrawer({super.key, required this.moreItems, required this.isKid});

  final List<NavItem> moreItems;
  final bool isKid;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final LedgerPalette p = context.palette;
    final SessionState? session = ref.watch(sessionProvider).valueOrNull;
    final AuthUser? user = session?.effectiveUser;
    final String location = GoRouterState.of(context).matchedLocation;

    return Drawer(
      backgroundColor: p.card,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 22,
                    backgroundColor: p.primary,
                    child: Text(
                      user == null ? '?' : TrFormat.initials(user.name),
                      style: TextStyle(color: p.onPrimary, fontWeight: FontWeight.w800),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          user?.name ?? 'Cüzdan Koçu',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                            color: p.foreground,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          user == null
                              ? ''
                              : '${user.roleLabel}${user.isDemo ? ' • Demo' : ''}',
                          style: TextStyle(fontSize: 12, color: p.mutedForeground),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (session?.activeProfileUser != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                child: HardShadowCard(
                  color: p.accent.withValues(alpha: 0.22),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    child: Row(
                      children: [
                        Icon(Icons.swap_horiz, size: 18, color: p.onAccent),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Aktif profil: ${session!.activeProfileUser!.name}',
                            style: TextStyle(fontSize: 12.5, color: p.foreground),
                          ),
                        ),
                        TextButton(
                          onPressed: () async {
                            Navigator.of(context).pop();
                            await ref.read(sessionProvider.notifier).backToSelf();
                          },
                          child: const Text('Kendime dön'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            const Divider(height: 24),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: [
                  for (final NavItem item in moreItems)
                    ListTile(
                      leading: Icon(item.icon),
                      title: Text(item.label),
                      selected: location.startsWith(item.location),
                      selectedColor: p.primary,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      onTap: () {
                        Navigator.of(context).pop();
                        context.go(item.location);
                      },
                    ),
                ],
              ),
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.logout),
              title: const Text('Çıkış'),
              onTap: () async {
                Navigator.of(context).pop();
                await ref.read(sessionProvider.notifier).logout();
                if (context.mounted) context.go('/login');
              },
            ),
          ],
        ),
      ),
    );
  }
}

