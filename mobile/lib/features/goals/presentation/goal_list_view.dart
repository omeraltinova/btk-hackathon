import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:cuzdan_kocu/core/models/finance_models.dart';
import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/core/widgets/ledger_sheet.dart';
import 'package:cuzdan_kocu/core/widgets/receipt_tape.dart';
import 'package:cuzdan_kocu/core/widgets/section_header.dart';
import 'package:cuzdan_kocu/core/widgets/stamp_label.dart';
import 'package:cuzdan_kocu/core/widgets/state_views.dart';
import 'package:cuzdan_kocu/features/goals/application/saving_goals_providers.dart';
import 'package:cuzdan_kocu/features/goals/presentation/goal_format.dart';
import 'package:cuzdan_kocu/features/goals/presentation/goal_tile.dart';
import 'package:cuzdan_kocu/features/goals/presentation/goal_widgets.dart';

/// The Hedefler surface: intro card, then loading, error, empty or the grouped ledger.
/// Pull-to-refresh reloads the goals and their progress.
class GoalsListBody extends ConsumerWidget {
  const GoalsListBody({super.key, required this.onCreate, required this.onOpenGoal});

  final VoidCallback onCreate;
  final ValueChanged<String> onOpenGoal;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final goals = ref.watch(savingGoalsProvider);
    return RefreshIndicator(
      onRefresh: () => reloadSavingGoals(ref),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
        children: <Widget>[
          const _GoalsIntro(),
          const SizedBox(height: 16),
          goals.when(
            data: (items) => _GoalLedger(items: items, onCreate: onCreate, onOpen: onOpenGoal),
            loading: () => const LoadingBlock(),
            error: (error, _) => ErrorState(
              message: goalErrorText(error, 'Akıllı hedefler yüklenemedi.'),
              onRetry: () => ref.invalidate(savingGoalsProvider),
            ),
          ),
        ],
      ),
    );
  }
}

class _GoalsIntro extends StatelessWidget {
  const _GoalsIntro();

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    return ReceiptTape(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const StampLabel('Akıllı hedefler'),
          const SizedBox(height: 12),
          Text('Birikimi ve tasarrufu aynı defterde izle', style: textTheme.headlineSmall),
          const SizedBox(height: 8),
          Text(
            'Birikim hedefi belirli bir tutara ulaşmayı, tasarruf hedefi ise bir gider kategorisini kontrollü azaltmayı takip eder. İkisi de yatırım tavsiyesi değil, bütçe koçluğudur.',
            style: textTheme.bodyMedium?.copyWith(color: palette.mutedForeground),
          ),
        ],
      ),
    );
  }
}

class _GoalLedger extends StatelessWidget {
  const _GoalLedger({required this.items, required this.onCreate, required this.onOpen});

  final List<SavingGoalProgress> items;
  final VoidCallback onCreate;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context) {
    final accumulation = items
        .where((item) => item.goal.isAccumulation)
        .toList(growable: false);
    final reduction = items
        .where((item) => item.goal.isExpenseReduction)
        .toList(growable: false);
    return LedgerSheet(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const SectionHeader(eyebrow: 'Hedefler', title: 'Birikim ve tasarruf'),
          const SizedBox(height: 16),
          if (items.isEmpty)
            EmptyState(
              icon: Icons.flag_outlined,
              title: 'Henüz hedef yok.',
              message: 'Birikim tutarı veya gider azaltma hedefiyle başlayabilirsin.',
              action: FilledButton.icon(
                onPressed: onCreate,
                icon: const Icon(Icons.add),
                label: const Text('Hedef oluştur'),
              ),
            )
          else ...<Widget>[
            _GoalGroup(
              title: 'Birikim hedefleri',
              helper: 'Tatil, okul masrafı veya acil durum gibi tutara bağlı planlar.',
              entries: accumulation,
              onOpen: onOpen,
            ),
            const SizedBox(height: 22),
            _GoalGroup(
              title: 'Tasarruf hedefleri',
              helper: 'Market, eğlence veya fatura gibi giderleri kontrollü azaltma planları.',
              entries: reduction,
              onOpen: onOpen,
            ),
          ],
        ],
      ),
    );
  }
}

class _GoalGroup extends StatelessWidget {
  const _GoalGroup({
    required this.title,
    required this.helper,
    required this.entries,
    required this.onOpen,
  });

  final String title;
  final String helper;
  final List<SavingGoalProgress> entries;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(title, style: textTheme.titleMedium),
                  const SizedBox(height: 2),
                  Text(helper, style: textTheme.bodySmall),
                ],
              ),
            ),
            const SizedBox(width: 10),
            DecoratedBox(
              decoration: BoxDecoration(
                color: palette.background.withValues(alpha: 0.7),
                border: Border.all(color: palette.border),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                child: Text('${entries.length}', style: textTheme.labelMedium),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        for (final entry in entries)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: GoalTile(entry: entry, onTap: () => onOpen(entry.goal.id)),
          ),
      ],
    );
  }
}
