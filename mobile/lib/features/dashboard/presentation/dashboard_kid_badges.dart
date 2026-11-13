import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:cuzdan_kocu/core/format/text_case.dart';
import 'package:cuzdan_kocu/core/models/finance_models.dart';
import 'package:cuzdan_kocu/core/storage/app_preferences.dart';
import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/core/widgets/feedback.dart';
import 'package:cuzdan_kocu/features/dashboard/application/dashboard_calculations.dart';

/// Learn progress written by the finance-school feature: a string list of started
/// lesson ids. The web keeps the same list under this key in localStorage.
const String dashboardLessonProgressKey = 'cuzdan-kocu.learn.progress';

/// Six kid rewards (web: KidBadgesShelf). Tapping a badge explains how to earn it,
/// which replaces the web's hover tooltip.
class DashboardKidBadges extends ConsumerWidget {
  const DashboardKidBadges({
    super.key,
    required this.transactions,
    required this.goals,
    required this.incomeKurus,
    required this.expenseKurus,
  });

  final List<Transaction> transactions;
  final List<SavingGoal> goals;
  final int incomeKurus;
  final int expenseKurus;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final startedLessons =
        ref.watch(sharedPreferencesProvider).getStringList(dashboardLessonProgressKey) ??
        const <String>[];
    final badges = dashboardKidBadges(
      transactions: transactions,
      goals: goals,
      incomeKurus: incomeKurus,
      expenseKurus: expenseKurus,
      startedLessons: startedLessons.length,
    );
    final earnedCount = badges.where((badge) => badge.earned).length;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.card.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(palette.radiusLarge),
        border: Border.all(color: palette.border.withValues(alpha: 0.7)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    upperTr('Kazandığın rozetler'),
                    style: textTheme.labelSmall?.copyWith(color: palette.mutedForeground),
                  ),
                ),
                Text('$earnedCount/${badges.length}', style: textTheme.labelLarge),
              ],
            ),
            const SizedBox(height: 10),
            GridView.count(
              crossAxisCount: 3,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 0.85,
              children: <Widget>[
                for (final badge in badges) _BadgeTile(badge: badge),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _BadgeTile extends StatelessWidget {
  const _BadgeTile({required this.badge});

  final DashboardBadge badge;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final earned = badge.earned;
    final message = earned ? badge.detail : 'Henüz kazanılmadı — ${badge.detail}';

    return Opacity(
      opacity: earned ? 1 : 0.6,
      child: Material(
        color: earned
            ? palette.primary.withValues(alpha: 0.1)
            : palette.muted.withValues(alpha: 0.35),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: earned ? palette.primary.withValues(alpha: 0.45) : palette.border,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => showAppMessage(context, message),
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: earned ? palette.primary : palette.background.withValues(alpha: 0.8),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    earned ? _iconFor(badge.id) : Icons.lock_outline,
                    size: 18,
                    color: earned ? palette.primaryForeground : palette.mutedForeground,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  badge.title,
                  maxLines: 2,
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.labelMedium,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

IconData _iconFor(String id) => switch (id) {
  'first_move' => Icons.auto_awesome,
  'receipt_hero' => Icons.receipt_long,
  'budget_warden' => Icons.account_balance_wallet_outlined,
  'goal_keeper' => Icons.track_changes,
  'piggy_filler' => Icons.savings_outlined,
  _ => Icons.menu_book_outlined,
};
