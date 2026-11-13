import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/format/tr_format.dart';
import '../../core/theme/app_colors.dart';
import '../../data/api_client.dart';
import '../../data/models/domain.dart';
import '../../data/models/user.dart';
import '../../data/models/transaction.dart';
import '../../providers/data_providers.dart';
import '../../providers/providers.dart';
import '../../widgets/charts.dart';
import '../../widgets/common.dart';
import '../transactions/transaction_form_sheet.dart';
import '../transactions/transaction_tile.dart';
import 'insight_banner.dart';

/// Dashboard: summary stats, proactive insights, projection band, charts,
/// recent transactions, envelopes, benchmarks and the monthly share card.
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final LedgerPalette p = context.palette;
    final SessionState? session = ref.watch(sessionProvider).valueOrNull;
    final bool isKid = ref.watch(kidModeProvider);
    final AsyncValue<TransactionSummary> summary = ref.watch(summaryProvider);
    final AsyncValue<List<ProactiveInsight>> insights = ref.watch(insightsProvider);
    final AsyncValue<List<Transaction>> transactions = ref.watch(transactionsProvider);

    final AuthUser? user = session?.effectiveUser;
    final String firstName = (user?.name ?? '').split(' ').first;

    return RefreshIndicator(
      color: p.primary,
      backgroundColor: p.card,
      onRefresh: () async => bumpDataVersion(ref),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          // Greeting
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isKid ? 'Merhaba $firstName! 👋' : 'Merhaba $firstName',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: p.foreground,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isKid
                          ? 'Kumbara burada başlıyor!'
                          : 'Bu ay nasıl gidiyor, birlikte bakalım.',
                      style: TextStyle(fontSize: 13, color: p.mutedForeground),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Insights
          insights.when(
            loading: () => const SizedBox.shrink(),
            error: (Object e, StackTrace st) => const SizedBox.shrink(),
            data: (List<ProactiveInsight> list) {
              final List<ProactiveInsight> active = list.where((i) => !i.isDismissed).toList();
              if (active.isEmpty) return const SizedBox.shrink();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final ProactiveInsight insight in active.take(3))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: InsightBanner(insight: insight),
                    ),
                ],
              );
            },
          ),

          // Summary stats
          summary.when(
            loading: () => const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: CircularProgressIndicator(),
              ),
            ),
            error: (Object e, StackTrace st) => ErrorState(
              message: e is ApiException ? e.detail : 'Özet yüklenemedi.',
              onRetry: () => bumpDataVersion(ref),
            ),
            data: (TransactionSummary s) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (s.income == '0.00' && s.expense == '0.00') ...[
                  _OnboardingHero(onAdd: () => _openAddSheet(context, ref)),
                  const SizedBox(height: 16),
                ],
                Row(
                  children: [
                    Expanded(
                      child: StatCard(
                        label: 'Gelir',
                        value: TrFormat.money(s.income),
                        delta: s.incomeChangePercent == null
                            ? null
                            : 'Geçen aya göre ${TrFormat.percent(s.incomeChangePercent)}',
                        icon: Icons.trending_up,
                        valueColor: p.income,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: StatCard(
                        label: 'Gider',
                        value: TrFormat.money(s.expense),
                        delta: s.expenseChangePercent == null
                            ? null
                            : 'Geçen aya göre ${TrFormat.percent(s.expenseChangePercent)}',
                        icon: Icons.trending_down,
                        valueColor: p.expense,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                StatCard(
                  label: 'Bu ayın dengesi',
                  value: TrFormat.money(s.balance),
                  icon: Icons.account_balance_wallet_outlined,
                  valueColor: TrFormat.amountToKurus(s.balance) >= 0 ? p.income : p.expense,
                ),
                const SizedBox(height: 10),
                _MonthEndProjection(summary: s),
                const SizedBox(height: 16),
                // Category pie
                HardShadowCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SectionHeader(title: 'Kategori dağılımı'),
                      LedgerPieChart(
                        points: [
                          for (final TransactionCategoryTotal t in s.categoryTotals)
                            ChartPoint(t.categoryName, TrFormat.amountToKurus(t.amount)),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                // Envelopes strip
                if (s.envelopes.isNotEmpty) ...[
                  SectionHeader(
                    title: 'Zarflar',
                    trailing: 'Tümü',
                    onTrailingTap: () => context.go('/envelopes'),
                  ),
                  ...s.envelopes.take(3).map(
                        (BudgetEnvelope env) => Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: _EnvelopeRow(envelope: env),
                        ),
                      ),
                  const SizedBox(height: 8),
                ],
                // Share card
                _MonthlyShareCard(summary: s),
                const SizedBox(height: 16),
                _BenchmarksCard(categoryTotals: s.categoryTotals),
                const SizedBox(height: 16),
              ],
            ),
          ),

          // Recent transactions
          transactions.when(
            loading: () => const SizedBox.shrink(),
            error: (Object e, StackTrace st) => const SizedBox.shrink(),
            data: (List<Transaction> list) {
              if (list.isEmpty) return const SizedBox.shrink();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SectionHeader(
                    title: 'Son işlemler',
                    trailing: 'Tümü',
                    onTrailingTap: () => context.go('/transactions'),
                  ),
                  HardShadowCard(
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: [
                        for (final Transaction t in list.take(5))
                          TransactionTile(transaction: t, showDate: true),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  void _openAddSheet(BuildContext context, WidgetRef ref) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const TransactionFormSheet(),
    );
  }
}

/// Onboarding hero when there is no data yet (P2: always one insight).
class _OnboardingHero extends StatelessWidget {
  const _OnboardingHero({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final LedgerPalette p = context.palette;
    return HardShadowCard(
      color: p.accent.withValues(alpha: 0.25),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.auto_awesome, size: 18, color: p.onAccent),
              const SizedBox(width: 8),
              Text(
                'Proaktif koç',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.2,
                  color: p.onAccent,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Veri yüklemeye başla!',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: p.foreground,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'İlk gelir veya giderini ekle; koçun paneli anında dolmaya başlasın. '
            'Fişini fotoğraflayıp da bırakabilirsin.',
            style: TextStyle(fontSize: 13, color: p.mutedForeground, height: 1.45),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              FilledButton.icon(
                onPressed: onAdd,
                icon: const Icon(Icons.add, size: 18),
                label: const Text('İşlem ekle'),
              ),
              const SizedBox(width: 10),
              OutlinedButton.icon(
                onPressed: () => context.go('/receipts'),
                icon: const Icon(Icons.photo_camera_outlined, size: 18),
                label: const Text('Fiş tara'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Month-end projection band — current spend vs projected, budget line.
class _MonthEndProjection extends StatelessWidget {
  const _MonthEndProjection({required this.summary});

  final TransactionSummary summary;

  @override
  Widget build(BuildContext context) {
    final LedgerPalette p = context.palette;
    final DateTime now = DateTime.now();
    final int daysInMonth = DateTime(now.year, now.month + 1, 0).day;
    final int elapsedDays = now.day;
    final double currentExpense = TrFormat.amountToKurus(summary.expense).toDouble();
    final double projectedExpense =
        elapsedDays > 0 ? (currentExpense * daysInMonth) / elapsedDays : 0;
    final double budgeted = TrFormat.amountToKurus(summary.budgetedMonth).toDouble();
    final bool exceedsBudget = budgeted > 0 && projectedExpense > budgeted;
    final double scale = <double>[projectedExpense, budgeted, currentExpense, 1]
        .reduce((double a, double b) => a > b ? a : b) * 1.05;
    final double actualPercent = (currentExpense / scale * 100).clamp(0, 100);
    final double projectedPercent = (projectedExpense / scale * 100).clamp(0, 100);

    return HardShadowCard(
      color: p.muted.withValues(alpha: 0.4),
      shadowColor: p.border,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.insights_outlined, size: 16, color: p.mutedForeground),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Ay sonu projeksiyonu',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.2,
                    color: p.mutedForeground,
                  ),
                ),
              ),
              Text(
                'Tahmini ${TrFormat.formatKurus(projectedExpense.round())}',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: exceedsBudget ? p.destructive : p.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Projection band
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: SizedBox(
              height: 16,
              child: Stack(
                children: [
                  Container(color: p.input.withValues(alpha: 0.6)),
                  FractionallySizedBox(
                    widthFactor: projectedPercent / 100,
                    child: Container(
                      color: exceedsBudget
                          ? p.destructive.withValues(alpha: 0.35)
                          : p.accent.withValues(alpha: 0.45),
                    ),
                  ),
                  FractionallySizedBox(
                    widthFactor: actualPercent / 100,
                    child: Container(
                      color: exceedsBudget ? p.destructive : p.accent,
                      alignment: Alignment.centerRight,
                    ),
                  ),
                  if (budgeted > 0 && budgeted < scale)
                    Align(
                      alignment: Alignment((budgeted / scale) * 2 - 1, 0),
                      child: Container(width: 2.5, color: p.foreground),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            exceedsBudget
                ? 'Bu tempo ile bütçeyi aşabiliriz; zarflara göz atmak isteyebilirsin.'
                : 'Bu tempo ile ayı bütçe içinde kapatabiliriz.',
            style: TextStyle(fontSize: 11.5, color: p.mutedForeground),
          ),
        ],
      ),
    );
  }
}

/// Envelope progress row.
class _EnvelopeRow extends StatelessWidget {
  const _EnvelopeRow({required this.envelope});

  final BudgetEnvelope envelope;

  Color _statusColor(LedgerPalette p) => switch (envelope.status) {
        'over' => p.destructive,
        'watch' => p.accent,
        _ => p.primary,
      };

  @override
  Widget build(BuildContext context) {
    final LedgerPalette p = context.palette;
    final double usedPercent = TrFormat.percentValue(envelope.usedPercent).clamp(0, 130);
    final Color statusColor = _statusColor(p);
    return HardShadowCard(
      padding: const EdgeInsets.all(12),
      shadowColor: p.border,
      onTap: () => context.go('/envelopes'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                switch (envelope.status) {
                  'over' => Icons.priority_high_rounded,
                  'watch' => Icons.remove_circle_outline,
                  _ => Icons.check_circle_outline,
                },
                size: 15,
                color: statusColor,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  envelope.label,
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: p.foreground),
                ),
              ),
              Text(
                '${TrFormat.moneyPlain(envelope.spent)} / ${TrFormat.moneyPlain(envelope.budget)}',
                style: TextStyle(fontSize: 12, color: p.mutedForeground),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: usedPercent / 100,
              minHeight: 8,
              backgroundColor: p.input.withValues(alpha: 0.5),
              color: statusColor,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            envelope.status == 'over'
                ? 'Zarf doldu, ${TrFormat.money(envelope.remaining)} aşıldı'
                : 'Günde ${TrFormat.money(envelope.safeDailyAmount)} güvenli harcama',
            style: TextStyle(fontSize: 11.5, color: p.mutedForeground),
          ),
        ],
      ),
    );
  }
}

/// Monthly summary share card (share_plus text share).
class _MonthlyShareCard extends StatelessWidget {
  const _MonthlyShareCard({required this.summary});

  final TransactionSummary summary;

  @override
  Widget build(BuildContext context) {
    final LedgerPalette p = context.palette;
    final String period = TrFormat.monthLabel(DateTime.now());
    final TransactionCategoryTotal? top =
        summary.categoryTotals.isNotEmpty ? summary.categoryTotals.first : null;

    return HardShadowCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(title: 'Aylık özet kartı'),
          Text(
            period,
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: p.foreground,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _ShareStat(
                  label: 'Gelir',
                  value: TrFormat.money(summary.income),
                  color: p.income,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _ShareStat(
                  label: 'Gider',
                  value: TrFormat.money(summary.expense),
                  color: p.expense,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _ShareStat(
                  label: 'Denklik',
                  value: TrFormat.money(summary.balance),
                  color: p.primary,
                ),
              ),
            ],
          ),
          if (top != null) ...[
            const SizedBox(height: 10),
            Text(
              'En yüksek kategori: ${top.categoryName} — ${TrFormat.money(top.amount)}',
              style: TextStyle(fontSize: 12.5, color: p.mutedForeground),
            ),
          ],
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton.tonalIcon(
              onPressed: () {
                final String text = '$period — Cüzdan Koçu özeti\n'
                    'Gelir: ${TrFormat.money(summary.income)}\n'
                    'Gider: ${TrFormat.money(summary.expense)}\n'
                    'Denklik: ${TrFormat.money(summary.balance)}'
                    '${top != null ? '\nEn yüksek kategori: ${top.categoryName} (${TrFormat.money(top.amount)})' : ''}';
                Share.share(text, subject: '$period — Cüzdan Koçu');
              },
              icon: const Icon(Icons.share_outlined, size: 17),
              label: const Text('Paylaş'),
            ),
          ),
        ],
      ),
    );
  }
}

class _ShareStat extends StatelessWidget {
  const _ShareStat({required this.label, required this.value, required this.color});

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final LedgerPalette p = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: p.muted.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: p.border.withValues(alpha: 0.7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: p.mutedForeground),
          ),
          const SizedBox(height: 2),
          FittedBox(
            child: Text(
              value,
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: color),
            ),
          ),
        ],
      ),
    );
  }
}

/// Anonymized "average Turkish household" benchmark card (illustrative only).
class _BenchmarksCard extends StatelessWidget {
  const _BenchmarksCard({required this.categoryTotals});

  final List<TransactionCategoryTotal> categoryTotals;

  static const Map<String, double> kHouseholdBenchmarks = {
    'market': 4500,
    'fatura': 2200,
    'ulaşım': 1800,
    'okul': 1500,
    'eğitim': 1500,
    'harçlık': 900,
    'yemek': 1600,
    'akaryakıt': 1700,
    'telekom': 600,
    'ev': 3000,
    'eğlence': 700,
  };

  static double? _match(String categoryName) {
    final String key = categoryName.trim().toLowerCase();
    if (kHouseholdBenchmarks.containsKey(key)) return kHouseholdBenchmarks[key];
    for (final MapEntry<String, double> e in kHouseholdBenchmarks.entries) {
      if (key.contains(e.key)) return e.value;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final LedgerPalette p = context.palette;

    final List<({String name, int actual, int benchmark})> rows = <({String name, int actual, int benchmark})>[];
    for (final TransactionCategoryTotal t in categoryTotals) {
      final double? benchmark = _match(t.categoryName);
      if (benchmark == null) continue;
      final int actual = TrFormat.amountToKurus(t.amount);
      if (actual <= 0) continue;
      rows.add((
        name: t.categoryName,
        actual: actual,
        benchmark: (benchmark * 100).round(),
      ));
    }
    rows.sort((a, b) => (b.actual - b.benchmark).abs().compareTo((a.actual - a.benchmark).abs()));
    final List<({String name, int actual, int benchmark})> top = rows.take(4).toList();
    if (top.isEmpty) return const SizedBox.shrink();

    return HardShadowCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(title: 'Benzer ailelere göre'),
          Text(
            'Yaklaşık benchmark — gerçek bir panel verisi değildir, fikir vermek içindir.',
            style: TextStyle(fontSize: 11, color: p.mutedForeground),
          ),
          const SizedBox(height: 10),
          for (final ({String name, int actual, int benchmark}) row in top)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: [
                  Icon(
                    row.actual > row.benchmark ? Icons.trending_up : Icons.trending_down,
                    size: 16,
                    color: row.actual > row.benchmark ? p.destructive : p.income,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      row.name,
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: p.foreground),
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        'Sen: ${TrFormat.formatKurus(row.actual)}',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: p.foreground),
                      ),
                      Text(
                        'Benzer aile: ${TrFormat.formatKurus(row.benchmark)}',
                        style: TextStyle(fontSize: 11, color: p.mutedForeground),
                      ),
                    ],
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
