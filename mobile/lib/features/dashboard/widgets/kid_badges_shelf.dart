import 'package:cuzdan_kocu/core/theme/app_colors.dart';
import 'package:cuzdan_kocu/core/utils/format.dart';
import 'package:cuzdan_kocu/core/widgets/app_toast.dart';
import 'package:cuzdan_kocu/core/widgets/ledger_surfaces.dart';
import 'package:cuzdan_kocu/models/finance_models.dart';
import 'package:cuzdan_kocu/models/goal_models.dart';
import 'package:cuzdan_kocu/state/core_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class _KidBadge {
  const _KidBadge({
    required this.id,
    required this.title,
    required this.detail,
    required this.icon,
    required this.earned,
  });

  final String id;
  final String title;
  final String detail;
  final IconData icon;
  final bool earned;
}

double _goalProgressPct(SavingGoalModel goal) {
  final target =
      double.tryParse(
        (goal.isAccumulation
                ? (goal.targetAmount ?? '0')
                : goal.targetSpendingAmount)
            .replaceAll(',', '.'),
      ) ??
      0;
  if (!target.isFinite || target <= 0) return 0;
  final current = double.tryParse(goal.currentAmount.replaceAll(',', '.')) ?? 0;
  if (!current.isFinite) return 0;
  return ((current / target) * 100).clamp(0, 100);
}

/// 6-badge gamification shelf shown in Kid Lite mode, matching `KidBadgesShelf.tsx`.
class KidBadgesShelf extends ConsumerWidget {
  const KidBadgesShelf({
    super.key,
    required this.transactions,
    required this.goals,
    required this.incomeKurus,
    required this.expenseKurus,
  });

  final List<TransactionModel> transactions;
  final List<SavingGoalModel> goals;
  final int incomeKurus;
  final int expenseKurus;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final startedLessons = ref.read(localStoreProvider).readStartedLessonIds();

    final hasReceipt = transactions.any((t) => t.source == 'receipt_ocr');
    final balanceKurus = incomeKurus - expenseKurus;
    final hasAccumulationProgress = goals
        .where((g) => g.isAccumulation)
        .any((g) => amountToKurus(g.currentAmount) > 0);
    final hasGoalAt50 = goals.any(
      (g) => g.isCompleted || _goalProgressPct(g) >= 50,
    );

    final badges = <_KidBadge>[
      _KidBadge(
        id: 'first_move',
        title: 'İlk hareket',
        detail: 'İlk işlemini kaydettin.',
        icon: LucideIcons.sparkles,
        earned: transactions.isNotEmpty,
      ),
      _KidBadge(
        id: 'receipt_hero',
        title: 'Fiş kahramanı',
        detail: 'Bir fişi taradın.',
        icon: LucideIcons.receiptText,
        earned: hasReceipt,
      ),
      _KidBadge(
        id: 'budget_warden',
        title: 'Bütçe denetçisi',
        detail: 'Bu ay kumbaran artıda.',
        icon: LucideIcons.wallet,
        earned: balanceKurus > 0,
      ),
      _KidBadge(
        id: 'goal_keeper',
        title: 'Hedef bekçisi',
        detail: 'Bir hedefi yarıyı geçirdin.',
        icon: LucideIcons.target,
        earned: hasGoalAt50,
      ),
      _KidBadge(
        id: 'piggy_filler',
        title: 'Kumbara dolduran',
        detail: 'Birikim hedefine katkı yaptın.',
        icon: LucideIcons.piggyBank,
        earned: hasAccumulationProgress,
      ),
      _KidBadge(
        id: 'lesson_curious',
        title: 'Ders meraklısı',
        detail: 'İlk dersi açtın.',
        icon: LucideIcons.bookOpen,
        earned: startedLessons.isNotEmpty,
      ),
    ];

    final earnedCount = badges.where((b) => b.earned).length;

    return LedgerCard(
      backgroundColor: c.card.withValues(alpha: 0.78),
      borderColor: c.border.withValues(alpha: 0.72),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text(
                'KAZANDIĞIN ROZETLER',
                style: Theme.of(context).textTheme.labelSmall,
              ),
              const Spacer(),
              Text(
                '$earnedCount/${badges.length}',
                style: Theme.of(context).textTheme.labelMedium,
              ),
            ],
          ),
          const SizedBox(height: 12),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: badges.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
              childAspectRatio: 1.02,
            ),
            itemBuilder: (context, index) {
              final badge = badges[index];
              return InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () => showAppToast(
                  context,
                  badge.earned
                      ? '${badge.title}: ${badge.detail}'
                      : 'Henüz kazanılmadı — ${badge.detail}',
                ),
                child: Opacity(
                  opacity: badge.earned ? 1 : 0.62,
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: badge.earned
                          ? c.primary.withValues(alpha: 0.12)
                          : c.muted.withValues(alpha: 0.4),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: badge.earned
                            ? c.primary.withValues(alpha: 0.45)
                            : c.border.withValues(alpha: 0.7),
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: badge.earned
                                ? c.primary
                                : c.background.withValues(alpha: 0.85),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            badge.earned ? badge.icon : LucideIcons.lock,
                            size: 16,
                            color: badge.earned
                                ? c.primaryForeground
                                : c.mutedForeground,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          badge.title,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.labelMedium
                              ?.copyWith(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                height: 1.15,
                              ),
                        ),
                      ],
                    ),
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
