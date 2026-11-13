import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format/tr_format.dart';
import '../../core/theme/app_colors.dart';
import '../../data/api_client.dart';
import '../../data/models/domain.dart';
import '../../data/models/transaction.dart';
import '../../providers/data_providers.dart';
import '../../widgets/charts.dart';
import '../../widgets/common.dart';
import '../transactions/transaction_form_sheet.dart';
import '../transactions/transaction_tile.dart';

/// Gelir/Gider detay: monthly income vs expense chart, category breakdown,
/// full transaction list and recurring payment details.
class IncomeExpenseScreen extends ConsumerWidget {
  const IncomeExpenseScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final LedgerPalette p = context.palette;
    final AsyncValue<TransactionSummary> summary = ref.watch(summaryProvider);
    final AsyncValue<List<Transaction>> transactions = ref.watch(transactionsProvider);
    final AsyncValue<List<Subscription>> subscriptions = ref.watch(subscriptionsProvider);
    final Map<String, String> categoryNames = {
      for (final Category c in (ref.watch(categoriesProvider).valueOrNull ?? const <Category>[]))
        c.id: c.name,
    };

    return RefreshIndicator(
      color: p.primary,
      backgroundColor: p.card,
      onRefresh: () async => bumpDataVersion(ref),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          summary.when(
            loading: () => const Center(child: Padding(
              padding: EdgeInsets.all(32),
              child: CircularProgressIndicator(),
            )),
            error: (Object e, StackTrace st) => ErrorState(
              message: e is ApiException ? e.detail : 'Özet yüklenemedi.',
              onRetry: () => bumpDataVersion(ref),
            ),
            data: (TransactionSummary s) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                HardShadowCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SectionHeader(title: 'Gelir / Gider dengesi'),
                      LedgerBarChart(
                        points: [ChartPoint('Bu ay', TrFormat.amountToKurus(s.expense))],
                        incomePoints: [ChartPoint('Bu ay', TrFormat.amountToKurus(s.income))],
                        showIncome: true,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Geçen ay: gelir ${TrFormat.money(s.previousIncome)} • '
                        'gider ${TrFormat.money(s.previousExpense)}',
                        style: TextStyle(fontSize: 11.5, color: p.mutedForeground),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                if (s.categoryTotals.isNotEmpty) ...[
                  HardShadowCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SectionHeader(title: 'Kategori dağılımı'),
                        ...s.categoryTotals.map((TransactionCategoryTotal t) {
                          final double pct = TrFormat.percentValue(t.percentage);
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        t.categoryName,
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: p.foreground,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      '${TrFormat.money(t.amount)} • %${pct.toStringAsFixed(0)}',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        color: p.mutedForeground,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 5),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(999),
                                  child: LinearProgressIndicator(
                                    value: (pct / 100).clamp(0, 1),
                                    minHeight: 7,
                                    backgroundColor: p.input.withValues(alpha: 0.5),
                                    color: p.primary,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
              ],
            ),
          ),

          // Recurring payments
          subscriptions.when(
            loading: () => const SizedBox.shrink(),
            error: (Object e, StackTrace st) => const SizedBox.shrink(),
            data: (List<Subscription> subs) {
              if (subs.isEmpty) return const SizedBox.shrink();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SectionHeader(title: 'Tekrarlayan ödemeler'),
                  HardShadowCard(
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: [
                        for (final Subscription sub in subs.take(6))
                          SubscriptionTile(
                            subscription: sub,
                            categoryName:
                                sub.categoryId == null ? null : categoryNames[sub.categoryId],
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Aktif tekrarlayan kayıtlar günü geldiğinde otomatik olarak '
                    'gelir/gider işlemine yazılır. Gelecek ay tahmini kesin borç değildir.',
                    style: TextStyle(fontSize: 11, color: p.mutedForeground, height: 1.4),
                  ),
                  const SizedBox(height: 16),
                ],
              );
            },
          ),

          // Transactions list
          SectionHeader(title: 'İşlemler'),
          transactions.when(
            loading: () => const Center(child: Padding(
              padding: EdgeInsets.all(24),
              child: CircularProgressIndicator(),
            )),
            error: (Object e, StackTrace st) => ErrorState(
              message: e is ApiException ? e.detail : 'İşlemler yüklenemedi.',
              onRetry: () => bumpDataVersion(ref),
            ),
            data: (List<Transaction> list) {
              if (list.isEmpty) {
                return const EmptyState(
                  icon: Icons.receipt_long_outlined,
                  title: 'Henüz işlem yok',
                  message: 'İşlem ekledikçe burada detaylı görünecek.',
                );
              }
              return HardShadowCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    for (final Transaction t in list)
                      TransactionTile(
                        transaction: t,
                        categoryName: t.categoryId == null ? null : categoryNames[t.categoryId],
                        showDate: true,
                        onEdit: () => showModalBottomSheet<void>(
                          context: context,
                          isScrollControlled: true,
                          builder: (_) => TransactionFormSheet(existing: t),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
