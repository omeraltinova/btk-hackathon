import 'package:flutter/material.dart';

import '../../core/format/tr_format.dart';
import '../../core/theme/app_colors.dart';
import '../../data/models/domain.dart';
import '../../data/models/transaction.dart';
import '../../widgets/common.dart';

/// One transaction row — amount colored by type, category chip, source badge.
class TransactionTile extends StatelessWidget {
  const TransactionTile({
    super.key,
    required this.transaction,
    this.categoryName,
    this.showDate = false,
    this.onEdit,
    this.onDelete,
  });

  final Transaction transaction;
  final String? categoryName;
  final bool showDate;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final LedgerPalette p = context.palette;
    final bool isIncome = transaction.type == TransactionType.income;
    final Color amountColor = isIncome ? p.income : p.expense;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: (isIncome ? p.income : p.expense).withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(
              isIncome ? Icons.south_west : Icons.north_east,
              size: 18,
              color: amountColor,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  transaction.merchant?.isNotEmpty == true
                      ? transaction.merchant!
                      : transaction.description?.isNotEmpty == true
                          ? transaction.description!
                          : (categoryName ?? 'İşlem'),
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: p.foreground,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    if (categoryName != null && categoryName!.isNotEmpty) ...[
                      Flexible(
                        child: Text(
                          categoryName!,
                          style: TextStyle(fontSize: 11.5, color: p.mutedForeground),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Text(' • ', style: TextStyle(fontSize: 11.5, color: p.mutedForeground)),
                    ],
                    if (transaction.source != TransactionSource.manual) ...[
                      Text(
                        transaction.source.label,
                        style: TextStyle(fontSize: 11.5, color: p.mutedForeground),
                      ),
                      Text(' • ', style: TextStyle(fontSize: 11.5, color: p.mutedForeground)),
                    ],
                    Text(
                      showDate ? TrFormat.date(transaction.occurredAt) : TrFormat.date(transaction.occurredAt),
                      style: TextStyle(fontSize: 11.5, color: p.mutedForeground),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (onEdit != null || onDelete != null) ...[
            const SizedBox(width: 6),
            if (onEdit != null)
              _IconBtn(icon: Icons.edit_outlined, tooltip: 'İşlemi düzenle', onTap: onEdit!),
            if (onDelete != null) ...[
              const SizedBox(width: 2),
              _IconBtn(
                icon: Icons.delete_outline,
                tooltip: 'İşlemi sil',
                color: p.destructive,
                onTap: onDelete!,
              ),
            ],
            const SizedBox(width: 4),
          ],
          Text(
            TrFormat.transactionAmount(transaction.amount, transaction.type.name),
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: amountColor,
              letterSpacing: -0.2,
            ),
          ),
        ],
      ),
    );
  }
}

class _IconBtn extends StatelessWidget {
  const _IconBtn({required this.icon, required this.tooltip, required this.onTap, this.color});

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final LedgerPalette p = context.palette;
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Icon(icon, size: 17, color: color ?? p.mutedForeground),
        ),
      ),
    );
  }
}

/// Subscription (recurring) row used on income-expense and transactions screens.
class SubscriptionTile extends StatelessWidget {
  const SubscriptionTile({
    super.key,
    required this.subscription,
    this.categoryName,
    this.onEdit,
    this.onDelete,
  });

  final Subscription subscription;
  final String? categoryName;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final LedgerPalette p = context.palette;
    final bool isIncome = subscription.isIncome;
    final Color amountColor = isIncome ? p.income : p.expense;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: (isIncome ? p.income : p.expense).withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(
              isIncome ? Icons.payments_outlined : Icons.autorenew,
              size: 18,
              color: amountColor,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        subscription.name,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: p.foreground,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (!subscription.isActive)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: p.muted.withValues(alpha: 0.6),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          'Pasif',
                          style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: p.mutedForeground),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  '${subscription.recurrenceLabel.isNotEmpty ? subscription.recurrenceLabel : subscription.billingCycle}'
                  ' • Aylık karşılık ${TrFormat.money(subscription.monthlyEquivalent)}'
                  '${subscription.nextBillingDate != null ? ' • Sonraki: ${TrFormat.date(DateTime.parse(subscription.nextBillingDate!))}' : ''}',
                  style: TextStyle(fontSize: 11.5, color: p.mutedForeground),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          if (onEdit != null) ...[
            const SizedBox(width: 6),
            _IconBtn(icon: Icons.edit_outlined, tooltip: 'Düzenle', onTap: onEdit!),
          ],
          if (onDelete != null) ...[
            const SizedBox(width: 2),
            _IconBtn(
              icon: Icons.delete_outline,
              tooltip: 'Sil',
              color: p.destructive,
              onTap: onDelete!,
            ),
          ],
          const SizedBox(width: 4),
          Text(
            TrFormat.money(subscription.amount),
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: amountColor,
            ),
          ),
        ],
      ),
    );
  }
}
