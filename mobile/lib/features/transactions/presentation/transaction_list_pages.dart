import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/core/widgets/app_page_scaffold.dart';
import 'package:cuzdan_kocu/core/widgets/receipt_tape.dart';
import 'package:cuzdan_kocu/features/transactions/application/transaction_rules.dart';
import 'package:cuzdan_kocu/features/transactions/application/transactions_controller.dart';
import 'package:cuzdan_kocu/features/transactions/presentation/recurring_manage_sheet.dart';
import 'package:cuzdan_kocu/features/transactions/presentation/snapshot_gate.dart';
import 'package:cuzdan_kocu/features/transactions/presentation/transaction_actions.dart';
import 'package:cuzdan_kocu/features/transactions/presentation/transaction_format.dart';
import 'package:cuzdan_kocu/features/transactions/presentation/transaction_tiles.dart';

/// `Tüm işlemler`: every transaction the profile can see.
Future<void> openTransactionsList(BuildContext context) =>
    _openFullList(context, const TransactionsListPage());

/// `Tüm tekrarlayan kayıtlar`: every recurring rule with its row actions.
Future<void> openSubscriptionsList(BuildContext context) =>
    _openFullList(context, const SubscriptionsListPage());

/// `Tüm aylık tekrar etkileri`: monthly bars for all active rules.
Future<void> openRecurringImpact(BuildContext context) =>
    _openFullList(context, const RecurringImpactPage());

Future<void> _openFullList(BuildContext context, Widget page) => Navigator.of(
  context,
  rootNavigator: true,
).push<void>(MaterialPageRoute<void>(builder: (_) => page));

class TransactionsListPage extends ConsumerWidget {
  const TransactionsListPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(transactionsControllerProvider);
    return _FullListScaffold(
      title: 'Tüm işlemler',
      state: state,
      onRefresh: () => refreshTransactions(context, ref),
      onRetry: () => ref.invalidate(transactionsControllerProvider),
      describe: (snapshot) => 'Bu profilde görünen ${snapshot.transactions.length} işlem kaydı.',
      children: (snapshot) {
        if (snapshot.transactions.isEmpty) {
          return <Widget>[
            const _EmptyNote(
              title: 'Henüz işlem yok',
              message:
                  'İlk gerçek gelir veya giderini eklediğinde bu bölüm veritabanından dolacak.',
            ),
          ];
        }
        final names = categoryNamesById(snapshot.categories);
        return <Widget>[
          for (final transaction in snapshot.transactions) ...<Widget>[
            TransactionTile(
              transaction: transaction,
              categoryName: categoryLabel(transaction.categoryId, names),
              onTap: () => openTransactionEditor(context, transaction),
            ),
            const SizedBox(height: 10),
          ],
        ];
      },
    );
  }
}

class SubscriptionsListPage extends ConsumerWidget {
  const SubscriptionsListPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(transactionsControllerProvider);
    return _FullListScaffold(
      title: 'Tüm tekrarlayan kayıtlar',
      state: state,
      onRefresh: () => refreshTransactions(context, ref),
      onRetry: () => ref.invalidate(transactionsControllerProvider),
      describe: (snapshot) =>
          'Bu profilde görünen ${snapshot.subscriptions.length} tekrarlayan kayıt.',
      children: (snapshot) {
        if (snapshot.subscriptions.isEmpty) {
          return <Widget>[
            const _EmptyNote(
              title: 'Tekrarlayan kayıt yok',
              message: 'Maaş, kira geliri, abonelik veya fatura eklediğinde tekil tutarlar ve aylık toplam burada görünür.',
            ),
          ];
        }
        final names = categoryNamesById(snapshot.categories);
        return <Widget>[
          for (final subscription in snapshot.subscriptions) ...<Widget>[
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
        ];
      },
    );
  }
}

class RecurringImpactPage extends ConsumerWidget {
  const RecurringImpactPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(transactionsControllerProvider);
    return _FullListScaffold(
      title: 'Tüm aylık tekrar etkileri',
      state: state,
      onRefresh: () => refreshTransactions(context, ref),
      onRetry: () => ref.invalidate(transactionsControllerProvider),
      describe: (_) => 'Aktif tekrarlayan kayıtların aylık bütçeye etkisi.',
      children: (snapshot) => <Widget>[
        ReceiptTape(
          padding: const EdgeInsets.all(16),
          child: RecurringBarList(subscriptions: snapshot.subscriptions),
        ),
      ],
    );
  }
}

/// Shared frame for the full-list pages: app bar, description and pull-to-refresh.
class _FullListScaffold extends StatelessWidget {
  const _FullListScaffold({
    required this.title,
    required this.state,
    required this.onRefresh,
    required this.onRetry,
    required this.describe,
    required this.children,
  });

  final String title;
  final AsyncValue<TransactionsSnapshot> state;
  final Future<void> Function() onRefresh;
  final VoidCallback onRetry;
  final String Function(TransactionsSnapshot snapshot) describe;
  final List<Widget> Function(TransactionsSnapshot snapshot) children;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return AppPageScaffold(
      title: title,
      body: SnapshotGate(
        state: state,
        onRetry: onRetry,
        builder: (snapshot) => RefreshIndicator(
          onRefresh: onRefresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: <Widget>[
              Text(
                describe(snapshot),
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: palette.mutedForeground),
              ),
              const SizedBox(height: 14),
              ...children(snapshot),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyNote extends StatelessWidget {
  const _EmptyNote({required this.title, required this.message});

  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    return ReceiptTape(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(title, style: textTheme.headlineSmall),
          const SizedBox(height: 6),
          Text(message, style: textTheme.bodyMedium?.copyWith(color: palette.mutedForeground)),
        ],
      ),
    );
  }
}
