import 'package:flutter/material.dart';

import 'package:cuzdan_kocu/core/format/date_format.dart';
import 'package:cuzdan_kocu/core/format/money.dart';
import 'package:cuzdan_kocu/core/models/finance_models.dart';
import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/core/widgets/money_text.dart';
import 'package:cuzdan_kocu/core/widgets/receipt_tape.dart';
import 'package:cuzdan_kocu/features/transactions/presentation/transaction_format.dart';

/// Receipt-tape row for one transaction. Tapping opens the edit sheet.
class TransactionTile extends StatelessWidget {
  const TransactionTile({
    super.key,
    required this.transaction,
    required this.categoryName,
    required this.onTap,
  });

  final Transaction transaction;
  final String categoryName;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final amount = Money.fromApi(transaction.amount);
    final merchant = transaction.merchant;
    final note = transaction.description?.trim();
    final title = merchant ?? transaction.description ?? 'İsimsiz işlem';
    final showNote = note != null && note.isNotEmpty && note != merchant;
    final color = transaction.isIncome ? palette.income : palette.expense;

    return _TapSurface(
      onTap: onTap,
      child: ReceiptTape(
        padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.titleMedium,
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${transaction.isIncome ? 'Gelir' : 'Gider'} / $categoryName / ${formatDate(transaction.occurredAt)}',
                    style: textTheme.bodySmall,
                  ),
                  if (showNote) ...<Widget>[
                    const SizedBox(height: 4),
                    Text(
                      note,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                MoneyText.kurus(
                  transaction.isIncome ? amount : -amount,
                  signed: true,
                  style: textTheme.titleMedium?.copyWith(color: color),
                ),
                const SizedBox(height: 3),
                Text(
                  transaction.source == 'manual' ? 'Manuel' : 'Otomatik',
                  style: textTheme.labelSmall?.copyWith(color: palette.mutedForeground),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Recurring rule row with the row actions from the web: manage, toggle, delete.
class SubscriptionTile extends StatelessWidget {
  const SubscriptionTile({
    super.key,
    required this.subscription,
    required this.categoryName,
    required this.isBusy,
    required this.onManage,
    required this.onToggle,
    required this.onDelete,
  });

  final Subscription subscription;
  final String categoryName;
  final bool isBusy;
  final VoidCallback onManage;
  final VoidCallback onToggle;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final cycle = subscription.recurrenceLabel.isNotEmpty
        ? subscription.recurrenceLabel
        : billingCycleLabels[subscription.billingCycle] ?? subscription.billingCycle;
    final nextDate = subscription.nextBillingDate;
    final details = <String>[
      subscription.isIncome ? 'Gelir' : 'Gider',
      cycle,
      categoryName,
      if (nextDate != null) formatApiDate(nextDate),
    ].join(' / ');
    final amount = Money.fromApi(subscription.amount);
    final monthly = Money.fromApi(subscription.monthlyEquivalent);
    final color = subscription.isIncome ? palette.income : palette.expense;
    final buttonStyle = FilledButton.styleFrom(
      minimumSize: const Size(0, 36),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      textStyle: textTheme.labelMedium,
    );

    return ReceiptTape(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      subscription.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.titleMedium,
                    ),
                    const SizedBox(height: 3),
                    Text(details, style: textTheme.bodySmall),
                    if (subscription.merchant case final merchant?) ...<Widget>[
                      const SizedBox(height: 4),
                      Text(merchant, style: textTheme.bodySmall),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  MoneyText.kurus(
                    subscription.isIncome ? amount : -amount,
                    signed: true,
                    style: textTheme.titleMedium?.copyWith(color: color),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'Aylık etki ${Money.formatKurus(subscription.isIncome ? monthly : -monthly, signed: true)}',
                    style: textTheme.labelSmall?.copyWith(color: palette.mutedForeground),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              FilledButton(
                style: buttonStyle,
                onPressed: isBusy ? null : onManage,
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text('Yönet'),
                    SizedBox(width: 6),
                    Icon(Icons.edit_outlined, size: 15),
                  ],
                ),
              ),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 36),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  textStyle: textTheme.labelMedium,
                ),
                onPressed: isBusy ? null : onToggle,
                child: Text(subscription.isActive ? 'Pasifleştir' : 'Aktifleştir'),
              ),
              TextButton(
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, 36),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  textStyle: textTheme.labelMedium,
                ),
                onPressed: isBusy ? null : onDelete,
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text('Sil'),
                    SizedBox(width: 6),
                    Icon(Icons.delete_outline, size: 15),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Monthly-equivalent bars for active rules: income in primary, expense in accent.
class RecurringBarList extends StatelessWidget {
  const RecurringBarList({super.key, required this.subscriptions, this.limit, this.onShowAll});

  final List<Subscription> subscriptions;
  final int? limit;
  final VoidCallback? onShowAll;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final active = subscriptions.where((subscription) => subscription.isActive).toList();
    if (active.isEmpty) {
      return DecoratedBox(
        decoration: BoxDecoration(
          color: palette.background.withValues(alpha: 0.72),
          borderRadius: BorderRadius.circular(palette.radius),
          border: Border.all(color: palette.primary.withValues(alpha: 0.3)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text('Tekrarlayan kayıt grafiği boş', style: textTheme.titleMedium),
              const SizedBox(height: 6),
              Text(
                'Aktif düzenli gelir veya ödeme eklediğinde aylık etkileri çubuk grafik olarak görünecek.',
                style: textTheme.bodyMedium?.copyWith(color: palette.mutedForeground),
              ),
            ],
          ),
        ),
      );
    }

    final maxAmount = active.fold<int>(1, (largest, item) {
      final monthly = Money.fromApi(item.monthlyEquivalent);
      return monthly > largest ? monthly : largest;
    });
    final cap = limit;
    final visible = cap == null ? active : active.take(cap).toList();
    final hidden = active.length - visible.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (final subscription in visible) ...<Widget>[
          _BarRow(subscription: subscription, maxKurus: maxAmount),
          const SizedBox(height: 12),
        ],
        if (hidden > 0 && onShowAll != null)
          OutlinedButton(
            onPressed: onShowAll,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const Text('Tüm etkileri gör'),
                const SizedBox(width: 8),
                CountBadge(text: '+$hidden'),
              ],
            ),
          ),
      ],
    );
  }
}

class _BarRow extends StatelessWidget {
  const _BarRow({required this.subscription, required this.maxKurus});

  final Subscription subscription;
  final int maxKurus;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final monthly = Money.fromApi(subscription.monthlyEquivalent);
    final isIncome = subscription.isIncome;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                '${subscription.name}  ${isIncome ? 'Gelir' : 'Gider'}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.labelLarge,
              ),
            ),
            const SizedBox(width: 8),
            MoneyText.kurus(
              isIncome ? monthly : -monthly,
              signed: true,
              style: textTheme.labelLarge,
            ),
          ],
        ),
        const SizedBox(height: 6),
        LinearProgressIndicator(
          value: monthly / maxKurus,
          minHeight: 10,
          borderRadius: BorderRadius.circular(999),
          color: isIncome ? palette.primary : palette.accent,
          backgroundColor: palette.muted,
        ),
      ],
    );
  }
}

/// Small pill with a count, such as `+3` on a "Tümünü gör" button.
class CountBadge extends StatelessWidget {
  const CountBadge({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.primary.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        child: Text(text, style: Theme.of(context).textTheme.labelSmall),
      ),
    );
  }
}

/// Makes a non-Material card tappable with a visible ink splash on top of it.
class _TapSurface extends StatelessWidget {
  const _TapSurface({required this.onTap, required this.child});

  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: <Widget>[
        child,
        Positioned.fill(
          child: Material(
            color: Colors.transparent,
            child: InkWell(onTap: onTap),
          ),
        ),
      ],
    );
  }
}
