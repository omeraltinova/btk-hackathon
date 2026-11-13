import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:cuzdan_kocu/core/format/money.dart';
import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/core/widgets/receipt_tape.dart';
import 'package:cuzdan_kocu/core/widgets/section_header.dart';
import 'package:cuzdan_kocu/core/widgets/stamp_label.dart';
import 'package:cuzdan_kocu/features/transactions/application/transaction_rules.dart';
import 'package:cuzdan_kocu/features/transactions/application/transactions_controller.dart';
import 'package:cuzdan_kocu/features/transactions/presentation/recurring_manage_sheet.dart';
import 'package:cuzdan_kocu/features/transactions/presentation/snapshot_gate.dart';
import 'package:cuzdan_kocu/features/transactions/presentation/transaction_actions.dart';
import 'package:cuzdan_kocu/features/transactions/presentation/transaction_format.dart';
import 'package:cuzdan_kocu/features/transactions/presentation/transaction_list_pages.dart';
import 'package:cuzdan_kocu/features/transactions/presentation/transaction_tiles.dart';

const int _recentPreviewLimit = 5;
const int _recurringPreviewLimit = 4;

/// Monthly net of active recurring rules, with the first bars (web `Tekrarlayan aylık net`).
class RecurringSummaryCard extends ConsumerWidget {
  const RecurringSummaryCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final state = ref.watch(transactionsControllerProvider);
    return SnapshotGate(
      state: state,
      onRetry: () => ref.invalidate(transactionsControllerProvider),
      builder: (snapshot) {
        final subscriptions = snapshot.subscriptions;
        final income = recurringTotalKurus(subscriptions, incomeType);
        final expense = recurringTotalKurus(subscriptions, expenseType);
        return ReceiptTape(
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
                          'TEKRARLAYAN AYLIK NET',
                          style: textTheme.labelSmall?.copyWith(color: palette.mutedForeground),
                        ),
                        const SizedBox(height: 4),
                        Text(Money.formatKurus(income - expense), style: textTheme.headlineMedium),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  StampLabel('Toplam', tilt: false),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Gelir ${Money.formatKurus(income)} / gider ${Money.formatKurus(expense)}',
                style: textTheme.labelMedium?.copyWith(color: palette.mutedForeground),
              ),
              const SizedBox(height: 16),
              RecurringBarList(
                subscriptions: subscriptions,
                limit: _recurringPreviewLimit,
                onShowAll: () => openRecurringImpact(context),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Latest transactions (web `Son işlemler`). Tapping a row opens the edit sheet.
class RecentTransactionsSection extends ConsumerWidget {
  const RecentTransactionsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(transactionsControllerProvider);
    return SnapshotGate(
      state: state,
      onRetry: () => ref.invalidate(transactionsControllerProvider),
      builder: (snapshot) {
        final transactions = snapshot.transactions;
        final preview = transactions.take(_recentPreviewLimit).toList(growable: false);
        final hidden = transactions.length - preview.length;
        final names = categoryNamesById(snapshot.categories);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            SectionHeader(
              eyebrow: 'VERİTABANI KAYITLARI',
              title: 'Son işlemler',
              trailing: hidden > 0
                  ? _MoreButton(count: hidden, onPressed: () => openTransactionsList(context))
                  : null,
            ),
            const SizedBox(height: 12),
            if (transactions.isEmpty)
              const _EmptyTape(
                icon: Icons.calendar_month_outlined,
                title: 'Henüz işlem yok',
                message:
                    'İlk gerçek gelir veya giderini eklediğinde bu bölüm veritabanından dolacak.',
              )
            else
              for (final transaction in preview) ...<Widget>[
                TransactionTile(
                  transaction: transaction,
                  categoryName: categoryLabel(transaction.categoryId, names),
                  onTap: () => openTransactionEditor(context, transaction),
                ),
                const SizedBox(height: 10),
              ],
          ],
        );
      },
    );
  }
}

/// Recurring rules (web `Tekrarlayan kayıtlar`) with manage, toggle and delete.
class RecurringSection extends ConsumerWidget {
  const RecurringSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(transactionsControllerProvider);
    return SnapshotGate(
      state: state,
      onRetry: () => ref.invalidate(transactionsControllerProvider),
      builder: (snapshot) {
        final subscriptions = snapshot.subscriptions;
        final preview = subscriptions.take(_recurringPreviewLimit).toList(growable: false);
        final hidden = subscriptions.length - preview.length;
        final names = categoryNamesById(snapshot.categories);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            SectionHeader(
              eyebrow: 'YENİLENEN KAYITLAR',
              title: 'Tekrarlayan kayıtlar',
              trailing: hidden > 0
                  ? _MoreButton(count: hidden, onPressed: () => openSubscriptionsList(context))
                  : null,
            ),
            const SizedBox(height: 12),
            if (subscriptions.isEmpty)
              const _EmptyTape(
                icon: Icons.repeat,
                title: 'Tekrarlayan kayıt yok',
                message: 'Maaş, kira geliri, abonelik veya fatura eklediğinde tekil tutarlar ve aylık toplam burada görünür.',
              )
            else
              for (final subscription in preview) ...<Widget>[
                SubscriptionTile(
                  subscription: subscription,
                  categoryName: categoryLabel(subscription.categoryId, names),
                  isBusy: snapshot.busySubscriptionIds.contains(subscription.id),
                  onManage: () => showRecurringManageSheet(context, subscription: subscription),
                  onToggle: () => toggleSubscriptionActive(context, ref, subscription),
                  onDelete: () => confirmDeleteSubscription(context, ref, subscription),
                ),
                const SizedBox(height: 10),
              ],
          ],
        );
      },
    );
  }
}

class _MoreButton extends StatelessWidget {
  const _MoreButton({required this.count, required this.onPressed});

  final int count;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 36),
        padding: const EdgeInsets.symmetric(horizontal: 12),
      ),
      onPressed: onPressed,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const Text('Tümünü gör'),
          const SizedBox(width: 8),
          CountBadge(text: '+$count'),
        ],
      ),
    );
  }
}

class _EmptyTape extends StatelessWidget {
  const _EmptyTape({required this.icon, required this.title, required this.message});

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    return ReceiptTape(
      padding: const EdgeInsets.fromLTRB(18, 22, 18, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, color: palette.primary),
          const SizedBox(height: 14),
          Text(title, style: textTheme.headlineSmall),
          const SizedBox(height: 6),
          Text(message, style: textTheme.bodyMedium?.copyWith(color: palette.mutedForeground)),
        ],
      ),
    );
  }
}
