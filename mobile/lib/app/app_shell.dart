import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:cuzdan_kocu/core/auth/kid_mode.dart';
import 'package:cuzdan_kocu/core/widgets/active_profile_banner.dart';

class _Destination {
  const _Destination({
    required this.branch,
    required this.label,
    required this.icon,
    required this.selectedIcon,
  });

  final int branch;
  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

/// Adult and parent tabs. "Daha" holds the rest of the web sidebar.
const List<_Destination> _adultDestinations = <_Destination>[
  _Destination(
    branch: 0,
    label: 'Panel',
    icon: Icons.space_dashboard_outlined,
    selectedIcon: Icons.space_dashboard,
  ),
  _Destination(
    branch: 1,
    label: 'İşlemler',
    icon: Icons.receipt_long_outlined,
    selectedIcon: Icons.receipt_long,
  ),
  _Destination(branch: 2, label: 'Hedefler', icon: Icons.flag_outlined, selectedIcon: Icons.flag),
  _Destination(
    branch: 4,
    label: 'Koç',
    icon: Icons.chat_bubble_outline,
    selectedIcon: Icons.chat_bubble,
  ),
  _Destination(branch: 5, label: 'Daha', icon: Icons.apps_outlined, selectedIcon: Icons.apps),
];

/// Kid lite-mode tabs, mirroring the web kid navigation (Cüzdanım, Hareketler,
/// Hedefim, Öğren, Koç). The profile page is reached from the app bar.
const List<_Destination> _kidDestinations = <_Destination>[
  _Destination(
    branch: 0,
    label: 'Cüzdanım',
    icon: Icons.savings_outlined,
    selectedIcon: Icons.savings,
  ),
  _Destination(
    branch: 1,
    label: 'Hareketler',
    icon: Icons.receipt_long_outlined,
    selectedIcon: Icons.receipt_long,
  ),
  _Destination(branch: 2, label: 'Hedefim', icon: Icons.flag_outlined, selectedIcon: Icons.flag),
  _Destination(
    branch: 3,
    label: 'Öğren',
    icon: Icons.menu_book_outlined,
    selectedIcon: Icons.menu_book,
  ),
  _Destination(
    branch: 4,
    label: 'Koç',
    icon: Icons.auto_awesome_outlined,
    selectedIcon: Icons.auto_awesome,
  ),
];

/// Bottom navigation around the stateful shell. Branches that are not in the
/// bar (Öğren for adults) highlight the closest entry so the bar never goes blank.
class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isKid = ref.watch(isKidModeProvider);
    final destinations = isKid ? _kidDestinations : _adultDestinations;
    final currentBranch = navigationShell.currentIndex;
    final barBranch = isKid || currentBranch != 3 ? currentBranch : 5;
    final selectedIndex = destinations.indexWhere((item) => item.branch == barBranch);

    return Scaffold(
      body: Column(
        children: <Widget>[
          const ActiveProfileBanner(),
          Expanded(child: navigationShell),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: selectedIndex < 0 ? 0 : selectedIndex,
        onDestinationSelected: (index) {
          final target = destinations[index].branch;
          navigationShell.goBranch(target, initialLocation: target == currentBranch);
        },
        destinations: <Widget>[
          for (final item in destinations)
            NavigationDestination(
              icon: Icon(item.icon),
              selectedIcon: Icon(item.selectedIcon),
              label: item.label,
            ),
        ],
      ),
    );
  }
}
