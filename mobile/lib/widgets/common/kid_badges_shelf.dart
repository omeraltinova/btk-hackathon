import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/format/money.dart';
import '../../core/models/models.dart';
import '../../state/app_state.dart';
import '../../theme/ledger_surfaces.dart';
import '../../theme/ledger_tokens.dart';

class _KidBadge {
  const _KidBadge({
    required this.title,
    required this.detail,
    required this.icon,
    required this.earned,
  });

  final String title;
  final String detail;
  final IconData icon;
  final bool earned;
}

/// Playful 6-badge achievement shelf shown in Kid Lite mode.
/// Mirrors `frontend/components/KidBadgesShelf.tsx`.
class KidBadgesShelf extends StatelessWidget {
  const KidBadgesShelf({
    super.key,
    required this.transactions,
    required this.goals,
    required this.incomeKurus,
    required this.expenseKurus,
  });

  final List<AppTransaction> transactions;
  final List<SavingGoal> goals;
  final int incomeKurus;
  final int expenseKurus;

  double _goalPercent(SavingGoal goal) {
    final target = goal.goalType == 'accumulation'
        ? amountToKurus(goal.targetAmount ?? '0')
        : amountToKurus(goal.targetSpendingAmount);
    if (target <= 0) return 0;
    final current = amountToKurus(goal.currentAmount);
    return ((current / target) * 100).clamp(0.0, 100.0);
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppState>().store;
    final palette = context.ledger;
    final startedLessons = store.readStartedLessons();

    final hasReceipt = transactions.any((tx) => tx.source == 'receipt_ocr');
    final balanceKurus = incomeKurus - expenseKurus;
    final hasAccumulationProgress = goals
        .where((g) => g.goalType == 'accumulation')
        .any((g) => amountToKurus(g.currentAmount) > 0);
    final hasGoalAt50 = goals.any((g) => g.status == 'completed' || _goalPercent(g) >= 50);

    final badges = <_KidBadge>[
      _KidBadge(
        title: 'İlk hareket',
        detail: 'İlk işlemini kaydettin.',
        icon: Icons.auto_awesome_rounded,
        earned: transactions.isNotEmpty,
      ),
      _KidBadge(
        title: 'Fiş kahramanı',
        detail: 'Bir fişi taradın.',
        icon: Icons.receipt_long_rounded,
        earned: hasReceipt,
      ),
      _KidBadge(
        title: 'Bütçe denetçisi',
        detail: 'Bu ay kumbaran artıda.',
        icon: Icons.account_balance_wallet_rounded,
        earned: balanceKurus > 0,
      ),
      _KidBadge(
        title: 'Hedef bekçisi',
        detail: 'Bir hedefi yarıyı geçirdin.',
        icon: Icons.track_changes_rounded,
        earned: hasGoalAt50,
      ),
      _KidBadge(
        title: 'Kumbara dolduran',
        detail: 'Birikim hedefine katkı yaptın.',
        icon: Icons.savings_rounded,
        earned: hasAccumulationProgress,
      ),
      _KidBadge(
        title: 'Ders meraklısı',
        detail: 'İlk dersi açtın.',
        icon: Icons.menu_book_rounded,
        earned: startedLessons.isNotEmpty,
      ),
    ];

    final earnedCount = badges.where((b) => b.earned).length;

    return LedgerSheet(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(child: Eyebrow('Kazandığın rozetler')),
              Text(
                '$earnedCount/${badges.length}',
                style: Theme.of(context).textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w800),
              ),
            ],
          ),
          const SizedBox(height: 12),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: badges.length,
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 175,
              mainAxisExtent: 112,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
            ),
            itemBuilder: (context, index) {
              final badge = badges[index];
              return Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: badge.earned
                      ? palette.primary.withValues(alpha: 0.12)
                      : palette.muted.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: badge.earned
                        ? palette.primary.withValues(alpha: 0.45)
                        : palette.border.withValues(alpha: 0.65),
                  ),
                ),
                child: Opacity(
                  opacity: badge.earned ? 1.0 : 0.6,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: badge.earned ? palette.primary : palette.card,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          badge.earned ? badge.icon : Icons.lock_outline_rounded,
                          size: 17,
                          color: badge.earned ? palette.onPrimary : palette.mutedForeground,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        badge.title,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      Text(
                        badge.detail,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: palette.mutedForeground,
                          fontSize: 10.5,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
