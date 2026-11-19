import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../state/app_state.dart';
import '../../theme/ledger_surfaces.dart';
import '../../theme/ledger_tokens.dart';
import 'active_profile_banner.dart';
import 'notification_sheet.dart';

class _NavItemSpec {
  const _NavItemSpec({
    required this.route,
    required this.label,
    required this.icon,
    this.subtitle,
  });

  final AppRoute route;
  final String label;
  final IconData icon;
  final String? subtitle;
}

/// Mobile-first adaptive shell: sticky AppBar, phone 5-item NavigationBar + Menü sheet,
/// and tablet/desktop NavigationRail (`>= 840px`). Enforces Kid Lite Mode navigation gating.
class AppScaffold extends StatelessWidget {
  const AppScaffold({
    super.key,
    required this.child,
  });

  final Widget child;

  List<_NavItemSpec> _primaryItems(bool isKid) {
    return <_NavItemSpec>[
      _NavItemSpec(
        route: AppRoute.dashboard,
        label: isKid ? 'Ana Sayfa' : 'Panel',
        icon: Icons.home_rounded,
      ),
      const _NavItemSpec(
        route: AppRoute.transactions,
        label: 'İşlemler',
        icon: Icons.receipt_long_rounded,
      ),
      const _NavItemSpec(
        route: AppRoute.chat,
        label: 'Koç',
        icon: Icons.forum_rounded,
      ),
      const _NavItemSpec(
        route: AppRoute.goals,
        label: 'Hedefler',
        icon: Icons.track_changes_rounded,
      ),
    ];
  }

  List<_NavItemSpec> _allItems({required bool isKid, required String role}) {
    return <_NavItemSpec>[
      _NavItemSpec(
        route: AppRoute.dashboard,
        label: isKid ? 'Ana Sayfa' : 'Panel',
        icon: Icons.home_rounded,
        subtitle: isKid ? 'Kumbaran ve rozetlerin' : 'Aylık özet ve projeksiyon',
      ),
      _NavItemSpec(
        route: AppRoute.transactions,
        label: 'İşlemler',
        icon: Icons.receipt_long_rounded,
        subtitle: isKid ? 'Harcamalar ve fiş tarama' : 'Tek seferlik, tekrarlayan ve fiş OCR',
      ),
      if (!isKid)
        const _NavItemSpec(
          route: AppRoute.incomeExpense,
          label: 'Gelir / Gider',
          icon: Icons.pie_chart_outline_rounded,
          subtitle: 'Tarih filtreleri, zarflar ve tekrar analizleri',
        ),
      _NavItemSpec(
        route: AppRoute.goals,
        label: 'Hedefler',
        icon: Icons.track_changes_rounded,
        subtitle: isKid ? 'Birikim ve kumbara hedeflerin' : 'Tasarruf, birikim hedefleri ve zarflar',
      ),
      _NavItemSpec(
        route: AppRoute.learn,
        label: isKid ? 'Öğren' : 'Dersler',
        icon: Icons.menu_book_rounded,
        subtitle: 'Finans Okulu, hafta sorusu ve quiz',
      ),
      const _NavItemSpec(
        route: AppRoute.chat,
        label: 'Sohbet',
        icon: Icons.forum_rounded,
        subtitle: 'Yapay zeka Koç ile yazılı ve sesli sohbet',
      ),
      const _NavItemSpec(
        route: AppRoute.chatHistory,
        label: 'Sohbet Geçmişi',
        icon: Icons.history_rounded,
        subtitle: 'Önceki konuşmaları gör veya devam et',
      ),
      if (!isKid && role != 'individual')
        const _NavItemSpec(
          route: AppRoute.family,
          label: 'Aile',
          icon: Icons.family_restroom_rounded,
          subtitle: 'Çocuk profilleri, aile özeti ve profil geçişi',
        ),
      _NavItemSpec(
        route: AppRoute.account,
        label: isKid ? 'Profilim' : 'Hesap',
        icon: Icons.person_rounded,
        subtitle: 'Profil, tema, veri dışa aktarımı ve sunucu',
      ),
      const _NavItemSpec(
        route: AppRoute.memory,
        label: 'Koç Hafızası',
        icon: Icons.psychology_rounded,
        subtitle: 'Koçun seni nasıl hatırladığını yönet',
      ),
    ];
  }

  String _routeTitle(AppRoute route, bool isKid) {
    return switch (route) {
      AppRoute.dashboard => isKid ? 'Kumbaram' : 'Özet Panel',
      AppRoute.transactions => 'İşlemler',
      AppRoute.incomeExpense => 'Gelir ve Gider',
      AppRoute.goals => 'Hedefler',
      AppRoute.learn => isKid ? 'Öğren' : 'Finans Okulu',
      AppRoute.chat => 'Koç Sohbeti',
      AppRoute.chatHistory => 'Sohbet Geçmişi',
      AppRoute.family => 'Aile Yönetimi',
      AppRoute.account => isKid ? 'Profilim' : 'Hesap',
      AppRoute.memory => 'Koç Hafızası',
    };
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final palette = context.ledger;
    final user = appState.activeUser;
    final isKid = appState.isKidMode;
    final role = user?.role ?? 'individual';
    final currentRoute = appState.currentRoute;
    final isWide = MediaQuery.sizeOf(context).width >= 840;

    final primary = _primaryItems(isKid);
    final all = _allItems(isKid: isKid, role: role);

    return Scaffold(
      backgroundColor: palette.background,
      body: Column(
        children: [
          const ActiveProfileBanner(),
          Expanded(
            child: Row(
              children: [
                if (isWide)
                  NavigationRail(
                    selectedIndex: all
                        .indexWhere((item) => item.route == currentRoute)
                        .clamp(0, all.length - 1),
                    labelType: NavigationRailLabelType.all,
                    backgroundColor: palette.card,
                    indicatorColor: palette.primary.withValues(alpha: 0.14),
                    onDestinationSelected: (idx) => appState.navigateTo(all[idx].route),
                    leading: Padding(
                      padding: const EdgeInsets.only(top: 10, bottom: 8),
                      child: BrandMark(size: 36),
                    ),
                    destinations: all
                        .map(
                          (item) => NavigationRailDestination(
                            icon: Icon(item.icon),
                            label: Text(item.label, textAlign: TextAlign.center),
                          ),
                        )
                        .toList(),
                  ),
                Expanded(
                  child: Column(
                    children: [
                      _TopHeaderBar(
                        title: _routeTitle(currentRoute, isKid),
                        userName: user?.name ?? '',
                        isKid: isKid,
                        unseenInsights: appState.unseenInsightsCount,
                        isDark: appState.themeMode == ThemeMode.dark,
                        onOpenNotifications: () => showNotificationCenterSheet(context),
                        onToggleTheme: () => appState.toggleTheme(),
                        onOpenAccount: () => appState.navigateTo(AppRoute.account),
                      ),
                      Expanded(child: child),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: isWide
          ? null
          : _MobileBottomBar(
              primaryItems: primary,
              currentRoute: currentRoute,
              onSelectPrimary: (route) => appState.navigateTo(route),
              onOpenMoreMenu: () => _showMoreMenuSheet(context, appState, all),
            ),
    );
  }

  Future<void> _showMoreMenuSheet(
    BuildContext context,
    AppState appState,
    List<_NavItemSpec> allItems,
  ) async {
    final primaryRoutes = _primaryItems(appState.isKidMode).map((e) => e.route).toSet();
    final overflowItems = allItems.where((item) => !primaryRoutes.contains(item.route)).toList();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: context.ledger.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetCtx) {
        final palette = context.ledger;
        final user = appState.activeUser;
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    const BrandMark(size: 36),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            user?.name ?? 'Cüzdan Koçu',
                            style: context.displayStyle(size: 18),
                          ),
                          Text(
                            appState.isKidMode
                                ? 'Çocuk Modu · Güvenli görünüm'
                                : (user?.email ?? ''),
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: palette.mutedForeground,
                            ),
                          ),
                        ],
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: () {
                        Navigator.of(sheetCtx).pop();
                        appState.logout();
                      },
                      icon: const Icon(Icons.logout_rounded, size: 16),
                      label: const Text('Çıkış'),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const Eyebrow('Diğer sayfalar'),
                const SizedBox(height: 8),
                for (final item in overflowItems) ...[
                  _OverflowMenuTile(
                    item: item,
                    selected: appState.currentRoute == item.route,
                    onTap: () {
                      Navigator.of(sheetCtx).pop();
                      appState.navigateTo(item.route);
                    },
                  ),
                  const SizedBox(height: 6),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _TopHeaderBar extends StatelessWidget {
  const _TopHeaderBar({
    required this.title,
    required this.userName,
    required this.isKid,
    required this.unseenInsights,
    required this.isDark,
    required this.onOpenNotifications,
    required this.onToggleTheme,
    required this.onOpenAccount,
  });

  final String title;
  final String userName;
  final bool isKid;
  final int unseenInsights;
  final bool isDark;
  final VoidCallback onOpenNotifications;
  final VoidCallback onToggleTheme;
  final VoidCallback onOpenAccount;

  @override
  Widget build(BuildContext context) {
    final palette = context.ledger;
    return Material(
      color: palette.card,
      child: SafeArea(
        bottom: false,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: palette.border.withValues(alpha: 0.7))),
          ),
          child: Row(
            children: [
              const BrandMark(size: 32),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.displayStyle(size: 18),
                    ),
                    if (userName.isNotEmpty)
                      Text(
                        isKid ? '$userName · Çocuk Modu' : userName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: isKid ? palette.primary : palette.mutedForeground,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                  ],
                ),
              ),
              IconButton(
                tooltip: isDark ? 'Açık temaya geç' : 'Koyu temaya geç',
                onPressed: onToggleTheme,
                icon: Icon(isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined),
              ),
              IconButton(
                tooltip: 'Bildirimler',
                onPressed: onOpenNotifications,
                icon: Badge(
                  isLabelVisible: unseenInsights > 0,
                  label: Text('$unseenInsights'),
                  backgroundColor: palette.primary,
                  textColor: palette.onPrimary,
                  child: const Icon(Icons.notifications_none_rounded),
                ),
              ),
              IconButton(
                tooltip: isKid ? 'Profilim' : 'Hesap',
                onPressed: onOpenAccount,
                icon: CircleAvatar(
                  radius: 15,
                  backgroundColor: palette.primary.withValues(alpha: 0.15),
                  child: Text(
                    userName.isNotEmpty ? userName.characters.first.toUpperCase() : 'C',
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: palette.primary,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MobileBottomBar extends StatelessWidget {
  const _MobileBottomBar({
    required this.primaryItems,
    required this.currentRoute,
    required this.onSelectPrimary,
    required this.onOpenMoreMenu,
  });

  final List<_NavItemSpec> primaryItems;
  final AppRoute currentRoute;
  final void Function(AppRoute route) onSelectPrimary;
  final VoidCallback onOpenMoreMenu;

  @override
  Widget build(BuildContext context) {
    final palette = context.ledger;
    final primaryIdx = primaryItems.indexWhere((i) => i.route == currentRoute);
    final selectedIndex = primaryIdx >= 0 ? primaryIdx : primaryItems.length;

    return NavigationBar(
      selectedIndex: selectedIndex,
      backgroundColor: palette.card,
      indicatorColor: palette.primary.withValues(alpha: 0.16),
      onDestinationSelected: (index) {
        if (index >= primaryItems.length) {
          onOpenMoreMenu();
        } else {
          onSelectPrimary(primaryItems[index].route);
        }
      },
      destinations: [
        for (final item in primaryItems)
          NavigationDestination(
            icon: Icon(item.icon),
            label: item.label,
          ),
        const NavigationDestination(
          icon: Icon(Icons.grid_view_rounded),
          label: 'Menü',
        ),
      ],
    );
  }
}

class _OverflowMenuTile extends StatelessWidget {
  const _OverflowMenuTile({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final _NavItemSpec item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.ledger;
    return Material(
      color: selected ? palette.primary.withValues(alpha: 0.12) : palette.background.withValues(alpha: 0.72),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: selected ? palette.primary.withValues(alpha: 0.5) : palette.border.withValues(alpha: 0.6),
            ),
          ),
          child: Row(
            children: [
              Icon(item.icon, color: selected ? palette.primary : palette.foreground),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.label,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: selected ? palette.primary : palette.foreground,
                      ),
                    ),
                    if (item.subtitle != null)
                      Text(
                        item.subtitle!,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(color: palette.mutedForeground),
                      ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: palette.mutedForeground),
            ],
          ),
        ),
      ),
    );
  }
}
