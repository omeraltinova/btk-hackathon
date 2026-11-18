// Adaptive mobile navigation shell mirroring `frontend/components/AppShell.tsx`:
// - Brand header (`Cüzdan Koçu` vs KidLite `Mini Cüzdan`), active child profile
//   return banner (`Aile profili: <Ad> · Dön`), notification bell, theme toggle
// - Bottom thumb-friendly `NavigationBar` + full `Drawer` covering all routes
//   (`Panel`, `İşlemler`, `Gelir/Gider`, `Hedefler`, `Zarflar`, `Dersler`,
//   `Sohbet`, `Aile` [if parent], `Hesap`, `Çıkış yap`)
// - Automatic KidLite mode (`Mini Cüzdan`: `Cüzdanım`, `Hareketler`, `Koç`,
//   `Hedefim`, `Öğren`, `Profilim`)

import 'package:flutter/material.dart';

import '../../core/app_state.dart';
import '../../core/theme.dart';
import '../../widgets/ledger_primitives.dart';
import '../../widgets/notification_bell_sheet.dart';
import '../../widgets/onboarding_tour_dialog.dart';
import '../account/account_screen.dart';
import '../chat/chat_screen.dart';
import '../dashboard/dashboard_screen.dart';
import '../family/family_screen.dart';
import '../goals/goals_screen.dart';
import '../learn/learn_screen.dart';
import '../transactions/transactions_hub_screen.dart';

class AppShell extends StatelessWidget {
  const AppShell({super.key});

  int _bottomIndexForDestination(AppDestination dest) {
    return switch (dest) {
      AppDestination.dashboard => 0,
      AppDestination.transactions || AppDestination.incomeExpense => 1,
      AppDestination.chat => 2,
      AppDestination.goals || AppDestination.envelopes => 3,
      AppDestination.learn => 4,
      AppDestination.family || AppDestination.account => 0,
    };
  }

  Widget _buildBody(AppState state) {
    return switch (state.destination) {
      AppDestination.dashboard => const DashboardScreen(),
      AppDestination.transactions => const TransactionsHubScreen(
        initialTab: TransactionsHubTab.transactions,
      ),
      AppDestination.incomeExpense => const TransactionsHubScreen(
        initialTab: TransactionsHubTab.incomeExpense,
      ),
      AppDestination.goals => const GoalsScreen(showEnvelopes: false),
      AppDestination.envelopes => const GoalsScreen(showEnvelopes: true),
      AppDestination.learn => const LearnScreen(),
      AppDestination.chat => const ChatScreen(),
      AppDestination.family => const FamilyScreen(),
      AppDestination.account => const AccountScreen(),
    };
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateScope.of(context);
    final tokens = context.ledger;
    final user = state.effectiveUser;
    final isKid = state.isKidMode;
    final bottomIndex = _bottomIndexForDestination(state.destination);

    return OnboardingTourLauncher(
      disabled: isKid,
      child: Scaffold(
        appBar: AppBar(
          titleSpacing: 6,
          title: Row(
            children: <Widget>[
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: tokens.primary.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  isKid
                      ? Icons.savings_rounded
                      : Icons.account_balance_wallet_rounded,
                  size: 19,
                  color: tokens.primary,
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      isKid ? 'Mini Cüzdan' : 'Cüzdan Koçu',
                      overflow: TextOverflow.ellipsis,
                      style: context.displayStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    if (user != null)
                      Text(
                        user.isDemo
                            ? '${user.name} · Demo'
                            : '${user.name} · ${user.role.labelTr}',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: tokens.mutedForeground,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          actions: <Widget>[
            const NotificationBellButton(),
            IconButton(
              tooltip: state.isDark ? 'Açık tema' : 'Koyu tema',
              onPressed: state.toggleTheme,
              icon: Icon(
                state.isDark
                    ? Icons.light_mode_outlined
                    : Icons.dark_mode_outlined,
              ),
            ),
            IconButton(
              tooltip: isKid ? 'Profilim' : 'Hesap',
              onPressed: () => state.navigateTo(AppDestination.account),
              icon: Icon(
                state.destination == AppDestination.account
                    ? Icons.account_circle_rounded
                    : Icons.account_circle_outlined,
                color: state.destination == AppDestination.account
                    ? tokens.primary
                    : null,
              ),
            ),
          ],
          bottom: state.hasActiveChildProfile
              ? PreferredSize(
                  preferredSize: const Size.fromHeight(40),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: tokens.accent.withValues(alpha: 0.22),
                      border: Border(
                        top: BorderSide(color: tokens.border),
                        bottom: BorderSide(color: tokens.border),
                      ),
                    ),
                    child: Row(
                      children: <Widget>[
                        Icon(
                          Icons.escalator_warning_rounded,
                          size: 16,
                          color: tokens.accentForeground,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Aile profili: ${state.activeChildUser?.name ?? ''}',
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: tokens.foreground,
                            ),
                          ),
                        ),
                        TextButton.icon(
                          style: TextButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                          ),
                          onPressed: state.clearActiveChildProfile,
                          icon: const Icon(Icons.undo_rounded, size: 15),
                          label: const Text('Ebeveyne dön'),
                        ),
                      ],
                    ),
                  ),
                )
              : PreferredSize(
                  preferredSize: const Size.fromHeight(1),
                  child: Divider(height: 1, color: tokens.border),
                ),
        ),
        drawer: _AppNavigationDrawer(state: state),
        body: GridPaperBackground(
          child: SafeArea(top: false, child: _buildBody(state)),
        ),
        bottomNavigationBar: NavigationBar(
          backgroundColor: tokens.card,
          indicatorColor: tokens.primary.withValues(alpha: 0.16),
          surfaceTintColor: Colors.transparent,
          selectedIndex: bottomIndex,
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
          onDestinationSelected: (int index) {
            final target = switch (index) {
              0 => AppDestination.dashboard,
              1 => AppDestination.transactions,
              2 => AppDestination.chat,
              3 => AppDestination.goals,
              _ => AppDestination.learn,
            };
            state.navigateTo(target);
          },
          destinations: isKid
              ? const <NavigationDestination>[
                  NavigationDestination(
                    icon: Icon(Icons.savings_outlined),
                    selectedIcon: Icon(Icons.savings_rounded),
                    label: 'Cüzdanım',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.receipt_long_outlined),
                    selectedIcon: Icon(Icons.receipt_long_rounded),
                    label: 'Hareketler',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.smart_toy_outlined),
                    selectedIcon: Icon(Icons.smart_toy_rounded),
                    label: 'Koç',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.flag_outlined),
                    selectedIcon: Icon(Icons.flag_rounded),
                    label: 'Hedefim',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.auto_stories_outlined),
                    selectedIcon: Icon(Icons.auto_stories_rounded),
                    label: 'Öğren',
                  ),
                ]
              : const <NavigationDestination>[
                  NavigationDestination(
                    icon: Icon(Icons.dashboard_outlined),
                    selectedIcon: Icon(Icons.dashboard_rounded),
                    label: 'Panel',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.receipt_long_outlined),
                    selectedIcon: Icon(Icons.receipt_long_rounded),
                    label: 'İşlemler',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.forum_outlined),
                    selectedIcon: Icon(Icons.forum_rounded),
                    label: 'Sohbet',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.track_changes_outlined),
                    selectedIcon: Icon(Icons.track_changes_rounded),
                    label: 'Hedefler',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.menu_book_outlined),
                    selectedIcon: Icon(Icons.menu_book_rounded),
                    label: 'Dersler',
                  ),
                ],
        ),
      ),
    );
  }
}

class _AppNavigationDrawer extends StatelessWidget {
  const _AppNavigationDrawer({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ledger;
    final user = state.effectiveUser;
    final isKid = state.isKidMode;

    void go(AppDestination dest) {
      Navigator.of(context).pop();
      state.navigateTo(dest);
    }

    return Drawer(
      backgroundColor: tokens.card,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  StampBadge(
                    label: isKid ? 'Mini Cüzdan' : 'Ev Defteri',
                    icon: isKid
                        ? Icons.savings_rounded
                        : Icons.menu_book_rounded,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    user?.name ?? 'Cüzdan Koçu',
                    style: context.displayStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  if (user != null)
                    Text(
                      user.email,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: tokens.mutedForeground,
                      ),
                    ),
                ],
              ),
            ),
            Divider(height: 1, color: tokens.border),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                children: <Widget>[
                  _DrawerTile(
                    icon: Icons.dashboard_rounded,
                    label: isKid ? 'Cüzdanım' : 'Panel (Özet)',
                    selected: state.destination == AppDestination.dashboard,
                    onTap: () => go(AppDestination.dashboard),
                  ),
                  _DrawerTile(
                    icon: Icons.receipt_long_rounded,
                    label: isKid ? 'Hareketler' : 'İşlemler & Fiş OCR',
                    selected: state.destination == AppDestination.transactions,
                    onTap: () => go(AppDestination.transactions),
                  ),
                  if (!isKid)
                    _DrawerTile(
                      icon: Icons.pie_chart_outline_rounded,
                      label: 'Gelir / Gider Analizi',
                      selected:
                          state.destination == AppDestination.incomeExpense,
                      onTap: () => go(AppDestination.incomeExpense),
                    ),
                  _DrawerTile(
                    icon: Icons.track_changes_rounded,
                    label: isKid ? 'Hedefim' : 'Birikim & Tasarruf Hedefleri',
                    selected: state.destination == AppDestination.goals,
                    onTap: () => go(AppDestination.goals),
                  ),
                  if (!isKid)
                    _DrawerTile(
                      icon: Icons.mail_outline_rounded,
                      label: 'Zarf Bütçesi',
                      selected: state.destination == AppDestination.envelopes,
                      onTap: () => go(AppDestination.envelopes),
                    ),
                  _DrawerTile(
                    icon: Icons.menu_book_rounded,
                    label: isKid ? 'Öğren' : 'Finans Okulu (Dersler)',
                    selected: state.destination == AppDestination.learn,
                    onTap: () => go(AppDestination.learn),
                  ),
                  _DrawerTile(
                    icon: Icons.forum_rounded,
                    label: isKid ? 'Koç' : 'Canlı Koç Sohbeti',
                    selected: state.destination == AppDestination.chat,
                    onTap: () => go(AppDestination.chat),
                  ),
                  if (state.canAccessFamily)
                    _DrawerTile(
                      icon: Icons.family_restroom_rounded,
                      label: 'Aile Özeti & Profiller',
                      selected: state.destination == AppDestination.family,
                      onTap: () => go(AppDestination.family),
                    ),
                  Divider(color: tokens.border),
                  _DrawerTile(
                    icon: Icons.manage_accounts_rounded,
                    label: isKid ? 'Profilim' : 'Hesap, Hafıza & Dışa Aktarım',
                    selected: state.destination == AppDestination.account,
                    onTap: () => go(AppDestination.account),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: tokens.border),
            Padding(
              padding: const EdgeInsets.all(12),
              child: OutlinedButton.icon(
                onPressed: () {
                  Navigator.of(context).pop();
                  state.signOut();
                },
                icon: Icon(
                  Icons.logout_rounded,
                  size: 18,
                  color: tokens.destructive,
                ),
                label: Text(
                  'Çıkış yap',
                  style: TextStyle(color: tokens.destructive),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DrawerTile extends StatelessWidget {
  const _DrawerTile({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ledger;
    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: ListTile(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        tileColor: selected ? tokens.primary.withValues(alpha: 0.12) : null,
        leading: Icon(
          icon,
          size: 21,
          color: selected ? tokens.primary : tokens.mutedForeground,
        ),
        title: Text(
          label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
            color: selected ? tokens.foreground : tokens.foreground,
          ),
        ),
        onTap: onTap,
      ),
    );
  }
}
