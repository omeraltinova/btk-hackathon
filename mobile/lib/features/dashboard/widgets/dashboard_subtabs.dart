import 'package:cuzdan_kocu/core/theme/app_colors.dart';
import 'package:cuzdan_kocu/state/auth_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Top segmented switcher matching `DashboardTabs` (`Özet` | `İşlemler` | `Gelir/Gider`).
class DashboardSubtabs extends ConsumerWidget {
  const DashboardSubtabs({super.key, required this.activeRoute});

  final String
  activeRoute; // '/dashboard' | '/transactions' | '/income-expense'

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isKid = ref.watch(isKidModeProvider);
    final c = context.colors;

    final tabs = <({String route, String title, String subtitle})>[
      (
        route: '/dashboard',
        title: isKid ? 'Cüzdanım' : 'Özet',
        subtitle: isKid ? 'Kumbara durumu' : 'Grafikler ve eğilimler',
      ),
      (
        route: '/transactions',
        title: isKid ? 'Hareketler' : 'İşlemler',
        subtitle: isKid ? 'Ekle ve fiş tara' : 'Tek seferlik ve tekrarlayan',
      ),
      if (!isKid)
        (
          route: '/income-expense',
          title: 'Gelir/Gider',
          subtitle: 'Detay ve dağılım',
        ),
    ];

    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: c.card.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(c.isKid ? 24 : 20),
        border: Border.all(color: c.border.withValues(alpha: 0.85)),
      ),
      child: Row(
        children: tabs.map((tab) {
          final isActive = activeRoute == tab.route;
          return Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(c.isKid ? 20 : 15),
              onTap: isActive ? null : () => context.go(tab.route),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: isActive ? c.primary : Colors.transparent,
                  borderRadius: BorderRadius.circular(c.isKid ? 20 : 15),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      tab.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: isActive ? c.primaryForeground : c.foreground,
                      ),
                    ),
                    Text(
                      tab.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontSize: 11,
                        color: isActive
                            ? c.primaryForeground.withValues(alpha: 0.82)
                            : c.mutedForeground,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}
