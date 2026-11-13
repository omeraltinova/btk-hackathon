import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:cuzdan_kocu/core/format/date_format.dart';
import 'package:cuzdan_kocu/core/models/finance_models.dart';
import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/core/widgets/money_text.dart';
import 'package:cuzdan_kocu/features/goals/application/saving_goals_providers.dart';
import 'package:cuzdan_kocu/features/goals/presentation/goal_format.dart';
import 'package:cuzdan_kocu/features/goals/presentation/goal_widgets.dart';

/// Recent expenses in the goal's category: the newest eight of the last 100 transactions.
class GoalRelatedSpending extends ConsumerWidget {
  const GoalRelatedSpending({
    super.key,
    required this.goal,
    required this.categoryId,
  });

  final SavingGoal goal;
  final String categoryId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final transactions = ref.watch(goalTransactionsProvider);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.muted.withValues(alpha: 0.35),
        border: Border.all(color: palette.border.withValues(alpha: 0.7)),
        borderRadius: BorderRadius.circular(palette.radiusLarge),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(Icons.checklist, size: 16, color: palette.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: GoalSectionLabel('${goal.categoryName} hedefiyle ilgili son hareketler'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            transactions.when(
              data: (items) => _SpendingList(
                items: _relatedSpending(items, goal.userId, categoryId),
              ),
              loading: () => const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (error, _) => Text(
                goalErrorText(error, 'Hareketler yüklenemedi.'),
                style: textTheme.bodyMedium?.copyWith(color: palette.mutedForeground),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

List<Transaction> _relatedSpending(
  List<Transaction> transactions,
  String userId,
  String categoryId,
) {
  return transactions
      .where(
        (transaction) =>
            transaction.isExpense &&
            transaction.userId == userId &&
            transaction.categoryId == categoryId,
      )
      .take(8)
      .toList(growable: false);
}

class _SpendingList extends StatelessWidget {
  const _SpendingList({required this.items});

  final List<Transaction> items;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return Text(
        'Bu hedefe ait yakın zamanda kayıtlı bir harcama bulunamadı.',
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
          color: context.palette.mutedForeground,
        ),
      );
    }
    return Column(
      children: <Widget>[
        for (var index = 0; index < items.length; index++) ...<Widget>[
          if (index > 0) const Divider(height: 1),
          _SpendingRow(transaction: items[index]),
        ],
      ],
    );
  }
}

class _SpendingRow extends StatelessWidget {
  const _SpendingRow({required this.transaction});

  final Transaction transaction;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  _spendingTitle(transaction),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.titleSmall,
                ),
                Text(formatDate(transaction.occurredAt), style: textTheme.bodySmall),
              ],
            ),
          ),
          const SizedBox(width: 12),
          MoneyText.api(transaction.amount, style: textTheme.titleSmall),
        ],
      ),
    );
  }
}

String _spendingTitle(Transaction transaction) {
  final merchant = transaction.merchant?.trim();
  if (merchant != null && merchant.isNotEmpty) return merchant;
  final description = transaction.description?.trim();
  if (description != null && description.isNotEmpty) return description;
  return 'Harcama';
}
