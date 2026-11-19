import 'package:cuzdan_kocu/core/theme/app_colors.dart';
import 'package:cuzdan_kocu/core/widgets/app_toast.dart';
import 'package:cuzdan_kocu/core/widgets/ledger_surfaces.dart';
import 'package:cuzdan_kocu/core/widgets/notification_bell.dart';
import 'package:cuzdan_kocu/core/widgets/wallet_logo.dart';
import 'package:cuzdan_kocu/state/auth_controller.dart';
import 'package:cuzdan_kocu/state/core_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class _NavDestination {
  const _NavDestination({
    required this.route,
    required this.label,
    required this.section,
    required this.icon,
  });

  final String route;
  final String label;
  final String section;
  final IconData icon;
}

const List<_NavDestination> _adultDrawerItems = <_NavDestination>[
  _NavDestination(
    route: '/dashboard',
    label: 'Panel',
    section: '01',
    icon: LucideIcons.layoutDashboard,
  ),
  _NavDestination(
    route: '/transactions',
    label: 'İşlemler',
    section: '02',
    icon: LucideIcons.walletCards,
  ),
  _NavDestination(
    route: '/income-expense',
    label: 'Gelir/Gider',
    section: '03',
    icon: LucideIcons.chartLine,
  ),
  _NavDestination(
    route: '/goals',
    label: 'Hedefler',
    section: '04',
    icon: LucideIcons.target,
  ),
  _NavDestination(
    route: '/goals?sekme=zarflar',
    label: 'Zarflar',
    section: '05',
    icon: LucideIcons.mail,
  ),
  _NavDestination(
    route: '/learn',
    label: 'Dersler',
    section: '06',
    icon: LucideIcons.bookOpen,
  ),
  _NavDestination(
    route: '/chat',
    label: 'Sohbet',
    section: '07',
    icon: LucideIcons.messageSquare,
  ),
  _NavDestination(
    route: '/family',
    label: 'Aile',
    section: '08',
    icon: LucideIcons.users,
  ),
  _NavDestination(
    route: '/account',
    label: 'Hesap',
    section: '09',
    icon: LucideIcons.userRound,
  ),
];

const List<_NavDestination> _kidDrawerItems = <_NavDestination>[
  _NavDestination(
    route: '/dashboard',
    label: 'Cüzdanım',
    section: '01',
    icon: LucideIcons.piggyBank,
  ),
  _NavDestination(
    route: '/transactions',
    label: 'Hareketler',
    section: '02',
    icon: LucideIcons.walletCards,
  ),
  _NavDestination(
    route: '/goals',
    label: 'Hedefim',
    section: '03',
    icon: LucideIcons.target,
  ),
  _NavDestination(
    route: '/learn',
    label: 'Öğren',
    section: '04',
    icon: LucideIcons.bookOpen,
  ),
  _NavDestination(
    route: '/chat',
    label: 'Koç',
    section: '05',
    icon: LucideIcons.sparkles,
  ),
  _NavDestination(
    route: '/account',
    label: 'Profilim',
    section: '06',
    icon: LucideIcons.userRound,
  ),
];

String _roleLabelTR(String role) => switch (role) {
  'parent' => 'Ebeveyn',
  'child' => 'Çocuk',
  _ => 'Bireysel',
};

String _initials(String name) {
  final parts = name
      .trim()
      .split(RegExp(r'\s+'))
      .where((p) => p.isNotEmpty)
      .toList();
  if (parts.isEmpty) return 'CK';
  return parts.take(2).map((p) => p[0].toUpperCase()).join();
}

String _pageTitleForLocation(Uri uri, {required bool isKid}) {
  final path = uri.path;
  final sekme = uri.queryParameters['sekme'];
  final zarf = uri.queryParameters['zarf'];
  if (path == '/dashboard') return isKid ? 'Cüzdanım' : 'Panel';
  if (path == '/transactions') return isKid ? 'Hareketler' : 'İşlemler';
  if (path == '/income-expense') return 'Gelir/Gider';
  if (path == '/goals') {
    if (sekme == 'zarflar' || zarf != null) return 'Zarflar';
    return isKid ? 'Hedefim' : 'Hedefler';
  }
  if (path == '/learn') return isKid ? 'Öğren' : 'Dersler';
  if (path == '/chat/history') return 'Sohbet geçmişi';
  if (path == '/chat') return isKid ? 'Koç' : 'Sohbet';
  if (path == '/family') return 'Aile';
  if (path == '/account/memory') return 'Koç hafızası';
  if (path == '/account') return isKid ? 'Profilim' : 'Hesap';
  return isKid ? 'Mini Cüzdan' : 'Cüzdan Koçu';
}

bool _isNavActive(String itemRoute, Uri currentUri) {
  final path = currentUri.path;
  final sekme = currentUri.queryParameters['sekme'];
  final zarf = currentUri.queryParameters['zarf'];
  final isEnvelopeView =
      path == '/goals' && (sekme == 'zarflar' || zarf != null);

  if (itemRoute == '/dashboard') return path == '/dashboard';
  if (itemRoute == '/goals?sekme=zarflar') return isEnvelopeView;
  if (itemRoute == '/goals') return path == '/goals' && !isEnvelopeView;
  return path == itemRoute || path.startsWith('$itemRoute/');
}

/// Mobile-first Ledger App Shell with bottom tab bar, slide-out full ledger
/// drawer, responsive desktop/tablet rail, persistent ActiveProfileBanner,
/// NotificationBell, and Light/Dark theme toggle.
class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.child, required this.currentUri});

  final Widget child;
  final Uri currentUri;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authProvider);
    final isKid = auth.isKid;
    final themeMode = ref.watch(themeModeProvider);
    final c = context.colors;
    final isWide = MediaQuery.of(context).size.width >= 960;

    final user = auth.effectiveUser ?? auth.sessionUser;
    final sessionRole = auth.sessionUser?.role ?? 'individual';
    final drawerItems = isKid
        ? _kidDrawerItems
        : sessionRole == 'individual'
        ? _adultDrawerItems.where((i) => i.route != '/family').toList()
        : _adultDrawerItems;

    final bottomTabs = <_NavDestination>[
      _NavDestination(
        route: '/dashboard',
        label: isKid ? 'Cüzdanım' : 'Panel',
        section: '01',
        icon: isKid ? LucideIcons.piggyBank : LucideIcons.layoutDashboard,
      ),
      _NavDestination(
        route: '/transactions',
        label: isKid ? 'Hareketler' : 'İşlemler',
        section: '02',
        icon: LucideIcons.walletCards,
      ),
      _NavDestination(
        route: '/chat',
        label: isKid ? 'Koç' : 'Koç',
        section: '03',
        icon: isKid ? LucideIcons.sparkles : LucideIcons.messageSquare,
      ),
      _NavDestination(
        route: '/goals',
        label: isKid ? 'Hedefim' : 'Hedefler',
        section: '04',
        icon: LucideIcons.target,
      ),
      _NavDestination(
        route: '/learn',
        label: isKid ? 'Öğren' : 'Dersler',
        section: '05',
        icon: LucideIcons.bookOpen,
      ),
    ];

    int selectedBottomIndex = bottomTabs.indexWhere((tab) {
      if (tab.route == '/dashboard') {
        return currentUri.path == '/dashboard' ||
            currentUri.path == '/income-expense';
      }
      if (tab.route == '/goals') return currentUri.path == '/goals';
      return currentUri.path == tab.route ||
          currentUri.path.startsWith('${tab.route}/');
    });

    final title = _pageTitleForLocation(currentUri, isKid: isKid);

    final bodyContent = Column(
      children: <Widget>[
        if (auth.isActingAsChild)
          _ActiveProfileBanner(childName: auth.activeChildProfile!.user.name),
        Expanded(child: child),
      ],
    );

    if (isWide) {
      return Scaffold(
        body: LedgerScaffoldBackground(
          child: Row(
            children: <Widget>[
              _DesktopLedgerSidebar(
                items: drawerItems,
                currentUri: currentUri,
                isKid: isKid,
                userName: user?.name ?? 'Cüzdan Koçu',
                userRole: user?.role ?? 'individual',
                isDemo: user?.isDemo ?? false,
              ),
              Expanded(
                child: Column(
                  children: <Widget>[
                    _ShellTopBar(
                      title: title,
                      showMenuButton: false,
                      themeMode: themeMode,
                      userInitials: _initials(user?.name ?? 'CK'),
                      onToggleTheme: () =>
                          ref.read(themeModeProvider.notifier).toggle(),
                      onProfileTap: () => context.go('/account'),
                    ),
                    Expanded(child: bodyContent),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      drawer: Drawer(
        backgroundColor: c.card,
        width: 296,
        child: _DrawerContent(
          items: drawerItems,
          currentUri: currentUri,
          isKid: isKid,
          userName: user?.name ?? 'Cüzdan Koçu',
          userRole: user?.role ?? 'individual',
          isDemo: user?.isDemo ?? false,
        ),
      ),
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(60),
        child: Builder(
          builder: (scaffoldCtx) => _ShellTopBar(
            title: title,
            showMenuButton: true,
            onMenuTap: () => Scaffold.of(scaffoldCtx).openDrawer(),
            themeMode: themeMode,
            userInitials: _initials(user?.name ?? 'CK'),
            onToggleTheme: () => ref.read(themeModeProvider.notifier).toggle(),
            onProfileTap: () => context.go('/account'),
          ),
        ),
      ),
      body: LedgerScaffoldBackground(child: bodyContent),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: c.card.withValues(alpha: 0.96),
          border: Border(
            top: BorderSide(color: c.border.withValues(alpha: 0.85)),
          ),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: c.foreground.withValues(alpha: 0.06),
              blurRadius: 16,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
            child: Row(
              children: List<Widget>.generate(bottomTabs.length, (i) {
                final tab = bottomTabs[i];
                final active = i == selectedBottomIndex;
                final isCenterCoach = i == 2;

                return Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: () => context.go(tab.route),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: EdgeInsets.symmetric(
                        vertical: isCenterCoach ? 8 : 6,
                        horizontal: 4,
                      ),
                      decoration: BoxDecoration(
                        color: active
                            ? c.primary
                            : isCenterCoach
                            ? c.accent.withValues(alpha: 0.22)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(isKid ? 20 : 16),
                        border: isCenterCoach && !active
                            ? Border.all(
                                color: c.accent.withValues(alpha: 0.55),
                              )
                            : null,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Icon(
                            tab.icon,
                            size: 20,
                            color: active
                                ? c.primaryForeground
                                : isCenterCoach
                                ? c.foreground
                                : c.mutedForeground,
                          ),
                          const SizedBox(height: 3),
                          Text(
                            tab.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.labelMedium
                                ?.copyWith(
                                  fontSize: 11,
                                  fontWeight: active
                                      ? FontWeight.w800
                                      : FontWeight.w600,
                                  color: active
                                      ? c.primaryForeground
                                      : isCenterCoach
                                      ? c.foreground
                                      : c.mutedForeground,
                                ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
        ),
      ),
    );
  }
}

class _ShellTopBar extends StatelessWidget {
  const _ShellTopBar({
    required this.title,
    required this.showMenuButton,
    required this.themeMode,
    required this.userInitials,
    required this.onToggleTheme,
    required this.onProfileTap,
    this.onMenuTap,
  });

  final String title;
  final bool showMenuButton;
  final VoidCallback? onMenuTap;
  final ThemeMode themeMode;
  final String userInitials;
  final VoidCallback onToggleTheme;
  final VoidCallback onProfileTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Material(
      color: c.background.withValues(alpha: 0.94),
      child: Container(
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(color: c.border.withValues(alpha: 0.72)),
          ),
        ),
        child: SafeArea(
          bottom: false,
          child: SizedBox(
            height: 58,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                children: <Widget>[
                  if (showMenuButton)
                    IconButton(
                      onPressed: onMenuTap,
                      tooltip: 'Menüyü aç',
                      icon: Icon(
                        LucideIcons.menu,
                        size: 22,
                        color: c.foreground,
                      ),
                    )
                  else
                    const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  const NotificationBellButton(),
                  IconButton(
                    tooltip: themeMode == ThemeMode.dark
                        ? 'Tema: koyu (açığa geç)'
                        : 'Tema: açık (karanlığa geç)',
                    onPressed: onToggleTheme,
                    icon: Icon(
                      themeMode == ThemeMode.dark
                          ? LucideIcons.moon
                          : LucideIcons.sun,
                      size: 20,
                      color: c.foreground,
                    ),
                  ),
                  const SizedBox(width: 2),
                  InkWell(
                    borderRadius: BorderRadius.circular(999),
                    onTap: onProfileTap,
                    child: Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: c.secondary,
                        shape: BoxShape.circle,
                        border: Border.all(color: c.border),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        userInitials,
                        style: Theme.of(context).textTheme.labelMedium
                            ?.copyWith(
                              fontSize: 12,
                              color: c.secondaryForeground,
                            ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ActiveProfileBanner extends ConsumerWidget {
  const _ActiveProfileBanner({required this.childName});

  final String childName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: c.accent.withValues(alpha: 0.24),
        border: Border(
          bottom: BorderSide(color: c.accent.withValues(alpha: 0.55)),
        ),
      ),
      child: Row(
        children: <Widget>[
          Icon(LucideIcons.baby, size: 17, color: c.foreground),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Aile profili: $childName',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelMedium
                  ?.copyWith(color: c.foreground, fontWeight: FontWeight.w800),
            ),
          ),
          TextButton.icon(
            style: TextButton.styleFrom(
              visualDensity: VisualDensity.compact,
              foregroundColor: c.foreground,
            ),
            onPressed: () async {
              await ref.read(authProvider.notifier).returnToParentProfile();
              if (context.mounted) {
                showAppToast(context, 'Ebeveyn profiline dönüldü.');
              }
            },
            icon: const Icon(LucideIcons.rotateCcw, size: 14),
            label: const Text('Dön'),
          ),
        ],
      ),
    );
  }
}

class _DesktopLedgerSidebar extends StatelessWidget {
  const _DesktopLedgerSidebar({
    required this.items,
    required this.currentUri,
    required this.isKid,
    required this.userName,
    required this.userRole,
    required this.isDemo,
  });

  final List<_NavDestination> items;
  final Uri currentUri;
  final bool isKid;
  final String userName;
  final String userRole;
  final bool isDemo;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      width: 272,
      decoration: BoxDecoration(
        color: c.card,
        border: Border(
          right: BorderSide(color: c.border.withValues(alpha: 0.8)),
        ),
      ),
      child: _DrawerContent(
        items: items,
        currentUri: currentUri,
        isKid: isKid,
        userName: userName,
        userRole: userRole,
        isDemo: isDemo,
        closeDrawerOnTap: false,
      ),
    );
  }
}

class _DrawerContent extends ConsumerWidget {
  const _DrawerContent({
    required this.items,
    required this.currentUri,
    required this.isKid,
    required this.userName,
    required this.userRole,
    required this.isDemo,
    this.closeDrawerOnTap = true,
  });

  final List<_NavDestination> items;
  final Uri currentUri;
  final bool isKid;
  final String userName;
  final String userRole;
  final bool isDemo;
  final bool closeDrawerOnTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final roleChip = isDemo
        ? 'Demo'
        : isKid
        ? 'Çocuk modu'
        : _roleLabelTR(userRole);

    return SafeArea(
      child: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    const WalletLogo(size: 42),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            isKid ? 'Mini Cüzdan' : 'Cüzdan Koçu',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          Text(
                            isKid
                                ? 'Senin küçük cüzdanın'
                                : 'Ev bütçesi defteri',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(children: <Widget>[StampLabel(text: roleChip)]),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: c.muted.withValues(alpha: 0.65),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: c.border),
                  ),
                  child: Row(
                    children: <Widget>[
                      CircleAvatar(
                        radius: 18,
                        backgroundColor: c.secondary,
                        child: Text(
                          _initials(userName),
                          style: TextStyle(
                            color: c.secondaryForeground,
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              userName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.titleSmall,
                            ),
                            Text(
                              _roleLabelTR(userRole),
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              children: <Widget>[
                for (final item in items) ...<Widget>[
                  _DrawerNavTile(
                    item: item,
                    isActive: _isNavActive(item.route, currentUri),
                    onTap: () {
                      if (closeDrawerOnTap) Navigator.of(context).pop();
                      context.go(item.route);
                    },
                  ),
                  const SizedBox(height: 6),
                ],
                const Divider(height: 22),
                _DrawerQuickLink(
                  icon: LucideIcons.history,
                  label: 'Sohbet geçmişi',
                  isActive: currentUri.path == '/chat/history',
                  onTap: () {
                    if (closeDrawerOnTap) Navigator.of(context).pop();
                    context.go('/chat/history');
                  },
                ),
                const SizedBox(height: 6),
                _DrawerQuickLink(
                  icon: LucideIcons.brainCircuit,
                  label: 'Koç hafızası',
                  isActive: currentUri.path == '/account/memory',
                  onTap: () {
                    if (closeDrawerOnTap) Navigator.of(context).pop();
                    context.go('/account/memory');
                  },
                ),
              ],
            ),
          ),
          Divider(height: 1, color: c.border.withValues(alpha: 0.75)),
          Padding(
            padding: const EdgeInsets.all(14),
            child: SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () async {
                  if (closeDrawerOnTap) Navigator.of(context).pop();
                  await ref.read(authProvider.notifier).logout();
                  if (context.mounted) context.go('/login');
                },
                icon: const Icon(LucideIcons.logOut, size: 17),
                label: const Text('Çıkış'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DrawerNavTile extends StatelessWidget {
  const _DrawerNavTile({
    required this.item,
    required this.isActive,
    required this.onTap,
  });

  final _NavDestination item;
  final bool isActive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(c.isKid ? 18 : 14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(
            color: isActive ? c.primary : c.muted.withValues(alpha: 0.42),
            borderRadius: BorderRadius.circular(c.isKid ? 18 : 14),
            boxShadow: isActive
                ? <BoxShadow>[
                    BoxShadow(
                      color: c.accent.withValues(alpha: 0.32),
                      offset: const Offset(4, 4),
                    ),
                  ]
                : null,
          ),
          child: Row(
            children: <Widget>[
              Text(
                item.section,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: (isActive ? c.primaryForeground : c.mutedForeground)
                      .withValues(alpha: 0.7),
                  letterSpacing: 0.5,
                ),
              ),
              const SizedBox(width: 10),
              Icon(
                item.icon,
                size: 18,
                color: isActive ? c.primaryForeground : c.mutedForeground,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  item.label,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: isActive ? c.primaryForeground : c.foreground,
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

class _DrawerQuickLink extends StatelessWidget {
  const _DrawerQuickLink({
    required this.icon,
    required this.label,
    required this.isActive,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool isActive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ListTile(
      dense: true,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      tileColor: isActive ? c.primary.withValues(alpha: 0.12) : null,
      leading: Icon(
        icon,
        size: 18,
        color: isActive ? c.primary : c.mutedForeground,
      ),
      title: Text(
        label,
        style: Theme.of(context).textTheme.titleSmall
            ?.copyWith(color: isActive ? c.primary : c.foreground),
      ),
      onTap: onTap,
    );
  }
}
