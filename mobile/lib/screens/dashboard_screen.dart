import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../core/api_client.dart';
import '../core/app_state.dart';
import '../core/auth_store.dart';
import '../core/content.dart';
import '../core/formatters.dart';
import '../core/models.dart';
import '../widgets/common.dart';
import 'goals_screen.dart';
import 'learn_screen.dart';
import 'shell.dart';
import 'transactions_screen.dart';

/// Monthly overview + proactive coach feed.
/// Web parity: `DashboardClient view="overview"`.
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  bool _loading = true;
  String? _error;
  List<Transaction> _transactions = [];
  List<Category> _categories = [];
  TransactionSummary? _summary;
  List<Subscription> _subscriptions = [];
  List<SavingGoal> _goals = [];
  List<ProactiveInsight> _insights = [];
  final Map<String, SavingGoalProgress> _progress = {};
  int _revision = -1;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final revision = context.watch<AuthStore>().profileRevision;
    if (revision != _revision) {
      _revision = revision;
      WidgetsBinding.instance.addPostFrameCallback((_) => _load());
    }
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    final auth = context.read<AuthStore>();
    try {
      // Best-effort first: materialize due subscriptions (web behavior).
      try {
        await auth.api.materializeRecurring();
      } catch (_) {}
      final results = await Future.wait<dynamic>([
        auth.guard(() => auth.api.transactions(limit: 50)),
        auth.guard(() => auth.api.categories()),
        auth.guard(() => auth.api.summary()),
        auth.guard(() => auth.api.subscriptions()),
        auth.guard(() => auth.api.savingGoals(status: 'active')),
        auth.guard(() => auth.api.insights()),
      ]);
      final goals = results[4] as List<SavingGoal>;
      final progress = <String, SavingGoalProgress>{};
      await Future.wait(goals.map((goal) async {
        try {
          progress[goal.id] = await auth.api.goalProgress(goal.id);
        } catch (_) {}
      }));
      if (!mounted) return;
      setState(() {
        _transactions = results[0] as List<Transaction>;
        _categories = results[1] as List<Category>;
        _summary = results[2] as TransactionSummary;
        _subscriptions = results[3] as List<Subscription>;
        _goals = goals;
        _insights = results[5] as List<ProactiveInsight>;
        _progress
          ..clear()
          ..addAll(progress);
        _loading = false;
      });
      _maybeShowTour();
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    }
  }

  Future<void> _maybeShowTour() async {
    if (!mounted) return;
    if (context.read<AuthStore>().isKid) return;
    if (await AppState.tourSeen()) return;
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const _TourDialog(),
    );
    await AppState.markTourSeen();
  }

  Future<void> _refreshInsights() async {
    final auth = context.read<AuthStore>();
    try {
      final insights =
          await auth.guard(() => auth.api.refreshInsights());
      if (mounted) setState(() => _insights = insights);
    } on ApiError catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  Future<void> _dismissInsight(ProactiveInsight insight) async {
    setState(() => _insights =
        _insights.where((i) => i.id != insight.id).toList());
    try {
      await context.read<AuthStore>().api.dismissInsight(insight.id);
    } on ApiError catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthStore>();
    final kid = auth.isKid;
    return Scaffold(
      appBar: CkAppBar(
        title: kid ? 'Cüzdanım' : 'Panel',
        automaticallyImplyLeading: false,
      ),
      body: _loading
          ? const LoadingView(label: 'Panel yükleniyor…')
          : _error != null
              ? ErrorView(message: _error!, onRetry: _load)
              : RefreshIndicator(
                  onRefresh: _load,
                  child: SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _HeroCard(
                          summary: _summary,
                          kid: kid,
                          userName:
                              auth.currentUser?.name.split(' ').first ?? '',
                        ),
                        const SizedBox(height: 12),
                        if (kid) ...[
                          _KidBadges(
                            transactions: _transactions,
                            summary: _summary,
                            goals: _goals,
                          ),
                          const SizedBox(height: 12),
                        ],
                        if (_transactions.isEmpty &&
                            _subscriptions.isEmpty) ...[
                          _EmptyHero(kid: kid),
                          const SizedBox(height: 12),
                        ],
                        if (_insights.isNotEmpty) ...[
                          _InsightBanner(
                            insight: _insights.first,
                            onRefresh: _refreshInsights,
                            onDismiss: () =>
                                _dismissInsight(_insights.first),
                          ),
                          const SizedBox(height: 12),
                        ],
                        _StatGrid(
                          summary: _summary,
                          subscriptions: _subscriptions,
                          kid: kid,
                        ),
                        const SizedBox(height: 12),
                        _ShareCard(
                          summary: _summary,
                          userName: auth.currentUser?.name ?? '',
                        ),
                        const SizedBox(height: 12),
                        _TrendCard(summary: _summary),
                        const SizedBox(height: 12),
                        if (!kid) ...[
                          _SpendingDonut(
                            summary: _summary,
                            categories: _categories,
                          ),
                          const SizedBox(height: 12),
                          _Benchmarks(summary: _summary),
                          const SizedBox(height: 12),
                        ],
                        _GoalRail(
                          goals: _goals,
                          progress: _progress,
                          kid: kid,
                        ),
                        const SizedBox(height: 12),
                        _EnvelopePreview(
                          summary: _summary,
                          kid: kid,
                        ),
                        const SizedBox(height: 24),
                      ],
                    ),
                  ),
                ),
    );
  }
}

// --- Hero -------------------------------------------------------------------

class _HeroCard extends StatelessWidget {
  const _HeroCard(
      {required this.summary, required this.kid, required this.userName});

  final TransactionSummary? summary;
  final bool kid;
  final String userName;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final summary = this.summary;
    return LedgerCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          StampLabel(
            text: kid ? 'Kumbaran' : 'Bu ay',
            icon: kid ? Icons.savings_outlined : Icons.wallet_outlined,
          ),
          const SizedBox(height: 10),
          Text(
            kid
                ? (userName.isEmpty
                    ? 'Merhaba!'
                    : 'Merhaba $userName!')
                : 'Aylık durumun',
            style: text.headlineSmall
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 12),
          if (summary == null)
            const Text('Özet yüklenemedi.')
          else
            Row(
              children: [
                Expanded(
                  child: _HeroAmount(
                    label: 'Gelir',
                    amount: summary.income,
                    color: scheme.primary,
                  ),
                ),
                Container(
                    width: 1,
                    height: 44,
                    color: scheme.outline.withValues(alpha: 0.6)),
                Expanded(
                  child: _HeroAmount(
                    label: 'Gider',
                    amount: summary.expense,
                    color: scheme.error,
                  ),
                ),
                Container(
                    width: 1,
                    height: 44,
                    color: scheme.outline.withValues(alpha: 0.6)),
                Expanded(
                  child: _HeroAmount(
                    label: 'Kalan',
                    amount: summary.balance,
                    color: scheme.onSurface,
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _HeroAmount extends StatelessWidget {
  const _HeroAmount(
      {required this.label, required this.amount, required this.color});

  final String label;
  final String amount;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Column(
        children: [
          Text(label, style: text.labelMedium),
          const SizedBox(height: 4),
          Text(
            formatAmount(amount),
            textAlign: TextAlign.center,
            style: text.titleMedium
                ?.copyWith(fontWeight: FontWeight.w800, color: color),
          ),
        ],
      ),
    );
  }
}

// --- Empty state hero --------------------------------------------------------

class _EmptyHero extends StatelessWidget {
  const _EmptyHero({required this.kid});

  final bool kid;

  @override
  Widget build(BuildContext context) {
    return LedgerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const StampLabel(
              text: 'Başlayalım', icon: Icons.eco_outlined),
          const SizedBox(height: 8),
          Text(
            kid ? 'İlk hareketini kaydet!' : 'Veri yüklemeye başla',
            style: Theme.of(context)
                .textTheme
                .titleLarge
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            kid
                ? 'Harçlığını veya ilk harcamanı ekle, kumbaran canlansın.'
                : 'İlk işlemini ekle ya da bir fiş tara; koçun sana özel içgörüler üretsin.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                  builder: (_) => const TransactionsScreen()),
            ),
            icon: const Icon(Icons.add),
            label: const Text('İşlem ekle'),
          ),
        ],
      ),
    );
  }
}

// --- Insight banner -----------------------------------------------------------

class _InsightBanner extends StatelessWidget {
  const _InsightBanner({
    required this.insight,
    required this.onRefresh,
    required this.onDismiss,
  });

  final ProactiveInsight insight;
  final Future<void> Function() onRefresh;
  final VoidCallback onDismiss;

  void _askCoach(BuildContext context) {
    context.read<AppState>().rememberPendingChatMessage(
          PendingChatMessage(
            message:
                'Bu içgörü için bana bir plan çıkar: ${insight.title} — ${insight.content}',
            source: 'dashboard',
            title: insight.title,
          ),
        );
    context.read<AppState>().requestTab(3);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final critical = insight.severity == 'critical';
    return LedgerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                critical
                    ? Icons.error_outline
                    : insight.severity == 'warning'
                        ? Icons.warning_amber_outlined
                        : Icons.lightbulb_outline,
                color: critical ? scheme.error : scheme.primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  insight.title,
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
              IconButton(
                tooltip: 'İçgörüleri yenile',
                icon: const Icon(Icons.refresh, size: 20),
                onPressed: onRefresh,
              ),
              IconButton(
                tooltip: 'Kapat',
                icon: const Icon(Icons.close, size: 20),
                onPressed: onDismiss,
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(insight.content,
              style: Theme.of(context).textTheme.bodyMedium),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.tonalIcon(
                onPressed: () => _askCoach(context),
                icon: const Icon(Icons.chat_bubble_outline, size: 18),
                label: const Text('Plan çıkar'),
              ),
              OutlinedButton.icon(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                      builder: (_) => const GoalsScreen()),
                ),
                icon: const Icon(Icons.flag_outlined, size: 18),
                label: const Text('Tasarruf hedefi aç'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// --- Stat grid ------------------------------------------------------------------

class _StatGrid extends StatelessWidget {
  const _StatGrid({
    required this.summary,
    required this.subscriptions,
    required this.kid,
  });

  final TransactionSummary? summary;
  final List<Subscription> subscriptions;
  final bool kid;

  @override
  Widget build(BuildContext context) {
    final summary = this.summary;
    if (summary == null) return const SizedBox.shrink();
    var recurringNet = 0;
    for (final sub in subscriptions) {
      if (!sub.isActive) continue;
      final monthly = amountToKurus(sub.monthlyEquivalent);
      recurringNet += sub.type == 'income' ? monthly : -monthly;
    }
    final tiles = kid
        ? [
            StatTile(
                label: 'Bu ay gelir',
                value: formatAmount(summary.income),
                icon: Icons.arrow_downward),
            StatTile(
                label: 'Bu ay gider',
                value: formatAmount(summary.expense),
                icon: Icons.arrow_upward),
            StatTile(
                label: 'Kumbaranda kalan',
                value: formatAmount(summary.balance),
                icon: Icons.savings_outlined,
                accent: true),
          ]
        : [
            StatTile(
                label: 'Aylık gelir',
                value: formatAmount(summary.income),
                sub: formatPercentTR(summary.incomeChangePercent),
                icon: Icons.trending_up),
            StatTile(
                label: 'Aylık gider',
                value: formatAmount(summary.expense),
                sub: formatPercentTR(summary.expenseChangePercent),
                icon: Icons.trending_down),
            StatTile(
                label: 'Bakiye',
                value: formatAmount(summary.balance),
                icon: Icons.account_balance_wallet_outlined,
                accent: true),
            StatTile(
              label: 'Tekrarlayan (aylık net)',
              value: formatKurus(recurringNet),
              icon: Icons.autorenew,
            ),
            StatTile(
              label: 'Bütçede kalan',
              value: formatAmount(summary.remainingBudget),
              sub: 'Limit: ${formatAmount(summary.budgetedMonth)}',
              icon: Icons.mail_outline,
            ),
          ];
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      childAspectRatio: 1.35,
      children: tiles,
    );
  }
}

// --- Share card -------------------------------------------------------------------

class _ShareCard extends StatelessWidget {
  const _ShareCard({required this.summary, required this.userName});

  final TransactionSummary? summary;
  final String userName;

  void _share(BuildContext context) {
    final summary = this.summary;
    if (summary == null) return;
    final income = amountToKurus(summary.income);
    final expense = amountToKurus(summary.expense);
    final rate = income > 0
        ? ((income - expense) / income * 100).toStringAsFixed(1)
        : '0';
    final top = summary.categoryTotals.take(3).map(
        (c) => '• ${c.categoryName}: ${formatAmount(c.amount)}');
    final text = [
      'Cüzdan Koçu — aylık özetim',
      'Gelir: ${formatAmount(summary.income)}',
      'Gider: ${formatAmount(summary.expense)}',
      'Net: ${formatAmount(summary.balance)}',
      'Tasarruf oranı: %$rate',
      ...top,
    ].join('\n');
    SharePlus.instance.share(ShareParams(text: text, subject: 'Aylık özet kartı'));
  }

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: summary == null ? null : () => _share(context),
      icon: const Icon(Icons.share_outlined),
      label: const Text('Aylık özet kartını paylaş'),
    );
  }
}

// --- Trend card ---------------------------------------------------------------------

class _TrendCard extends StatelessWidget {
  const _TrendCard({required this.summary});

  final TransactionSummary? summary;

  @override
  Widget build(BuildContext context) {
    final summary = this.summary;
    if (summary == null) return const SizedBox.shrink();
    final income = amountToKurus(summary.income);
    final prevIncome = amountToKurus(summary.previousIncome);
    final expense = amountToKurus(summary.expense);
    final prevExpense = amountToKurus(summary.previousExpense);
    return LedgerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionTitle(
              eyebrow: 'Eğilim', title: 'Geçen aya göre'),
          const SizedBox(height: 12),
          _TrendRow(
            label: 'Gelir',
            current: income,
            previous: prevIncome,
            change: formatPercentTR(summary.incomeChangePercent),
          ),
          const SizedBox(height: 10),
          _TrendRow(
            label: 'Gider',
            current: expense,
            previous: prevExpense,
            change: formatPercentTR(summary.expenseChangePercent),
          ),
        ],
      ),
    );
  }
}

class _TrendRow extends StatelessWidget {
  const _TrendRow({
    required this.label,
    required this.current,
    required this.previous,
    required this.change,
  });

  final String label;
  final int current;
  final int previous;
  final String change;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final max = [current, previous, 1].reduce((a, b) => a > b ? a : b);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(label,
                  style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: scheme.secondary.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(change,
                  style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                      color: scheme.onSecondary)),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Bu ay: ${formatKurus(current)}',
                      style: Theme.of(context).textTheme.bodySmall),
                  const SizedBox(height: 4),
                  RoundedProgressBar(
                      value: current / max, color: scheme.primary),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Geçen ay: ${formatKurus(previous)}',
                      style: Theme.of(context).textTheme.bodySmall),
                  const SizedBox(height: 4),
                  RoundedProgressBar(
                      value: previous / max,
                      color: scheme.tertiary),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

// --- Spending donut -------------------------------------------------------------------

class _SpendingDonut extends StatelessWidget {
  const _SpendingDonut({required this.summary, required this.categories});

  final TransactionSummary? summary;
  final List<Category> categories;

  @override
  Widget build(BuildContext context) {
    final summary = this.summary;
    if (summary == null || summary.categoryTotals.isEmpty) {
      return const SizedBox.shrink();
    }
    final scheme = Theme.of(context).colorScheme;
    final palette = [
      scheme.primary,
      scheme.tertiary,
      scheme.secondary,
      Colors.teal,
      Colors.orange,
      Colors.purple,
      Colors.blue,
      Colors.pink,
    ];
    final totals = summary.categoryTotals.take(8).toList();
    return LedgerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionTitle(
              eyebrow: 'Dağılım', title: 'Kategori harcamaları'),
          const SizedBox(height: 12),
          SizedBox(
            height: 190,
            child: PieChart(
              PieChartData(
                centerSpaceRadius: 52,
                sectionsSpace: 2,
                sections: [
                  for (var i = 0; i < totals.length; i++)
                    PieChartSectionData(
                      value: amountToKurus(totals[i].amount).toDouble(),
                      color: palette[i % palette.length],
                      radius: 62,
                      showTitle: false,
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < totals.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                      color: palette[i % palette.length],
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: Text(totals[i].categoryName)),
                  Text(
                    '${formatAmount(totals[i].amount)} · %${totals[i].percentage.replaceAll('.', ',')}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

// --- Benchmarks -------------------------------------------------------------------------

class _Benchmarks extends StatelessWidget {
  const _Benchmarks({required this.summary});

  final TransactionSummary? summary;

  @override
  Widget build(BuildContext context) {
    final totals = summary?.categoryTotals ?? [];
    final rows = <_BenchmarkRow>[];
    for (final entry in totals) {
      final benchmark = matchBenchmark(entry.categoryName);
      if (benchmark == null) continue;
      final actual = amountToKurus(entry.amount);
      if (actual <= 0) continue;
      final benchKurus = (benchmark * 100).round();
      rows.add(_BenchmarkRow(
        name: entry.categoryName,
        actual: actual,
        benchmark: benchKurus,
      ));
    }
    rows.sort((a, b) =>
        (b.actual - b.benchmark).abs().compareTo((a.actual - a.benchmark).abs()));
    final top = rows.take(4).toList();
    if (top.isEmpty) return const SizedBox.shrink();
    return LedgerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: SectionTitle(
                    eyebrow: 'Benzer ailelere göre',
                    title: 'Karşılaştırmalı kategori bandı'),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Theme.of(context)
                      .colorScheme
                      .surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: const Text('Yaklaşık değer',
                    style:
                        TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'Aşağıdaki rakamlar gerçek tüketici paneli verisi değildir; benzer büyüklükteki Türk aileleri için yaklaşık referans aralıklarıdır.',
            style: TextStyle(fontSize: 12),
          ),
          const SizedBox(height: 8),
          for (final row in top) _BenchmarkTile(row: row),
        ],
      ),
    );
  }
}

class _BenchmarkRow {
  _BenchmarkRow(
      {required this.name, required this.actual, required this.benchmark});

  final String name;
  final int actual;
  final int benchmark;
}

class _BenchmarkTile extends StatelessWidget {
  const _BenchmarkTile({required this.row});

  final _BenchmarkRow row;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final delta = row.actual - row.benchmark;
    final max = [row.actual, row.benchmark, 1]
        .reduce((a, b) => a > b ? a : b);
    final deltaText = delta == 0
        ? 'Eşit'
        : '${delta > 0 ? '+' : '-'}%${((delta.abs() / row.benchmark) * 100).round()} (${formatKurus(delta.abs())})';
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(row.name,
                    style: const TextStyle(fontWeight: FontWeight.w800)),
              ),
              Text(deltaText,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                    color: delta == 0
                        ? scheme.onSurface
                        : delta > 0
                            ? scheme.error
                            : scheme.primary,
                  )),
            ],
          ),
          const SizedBox(height: 8),
          Text('Sen · ${formatKurus(row.actual)}',
              style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 4),
          RoundedProgressBar(
              value: row.actual / max, color: scheme.primary, height: 8),
          const SizedBox(height: 6),
          Text('Benzer aile ortalaması · ${formatKurus(row.benchmark)}',
              style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 4),
          RoundedProgressBar(
              value: row.benchmark / max,
              color: scheme.tertiary,
              height: 8),
        ],
      ),
    );
  }
}

// --- Goal rail ------------------------------------------------------------------------------

class _GoalRail extends StatelessWidget {
  const _GoalRail(
      {required this.goals, required this.progress, required this.kid});

  final List<SavingGoal> goals;
  final Map<String, SavingGoalProgress> progress;
  final bool kid;

  @override
  Widget build(BuildContext context) {
    return LedgerCard(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const GoalsScreen()),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: SectionTitle(
                    eyebrow: kid ? 'Hedefim' : 'Hedef rayı',
                    title: goals.isEmpty
                        ? 'Henüz hedefin yok'
                        : '${goals.length} aktif hedef'),
              ),
              const Icon(Icons.chevron_right),
            ],
          ),
          if (goals.isNotEmpty) ...[
            const SizedBox(height: 8),
            for (final goal in goals.take(3))
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(child: Text(goal.title)),
                        Text(
                          '%${(progress[goal.id]?.progressPercent ?? '0').replaceAll('.', ',')}',
                          style: const TextStyle(
                              fontWeight: FontWeight.w800),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    RoundedProgressBar(
                      value: (double.tryParse(
                                  (progress[goal.id]?.progressPercent ??
                                          '0')
                                      .replaceAll(',', '.')) ??
                              0) /
                          100,
                      height: 8,
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}

// --- Envelope preview ---------------------------------------------------------------------------

class _EnvelopePreview extends StatelessWidget {
  const _EnvelopePreview({required this.summary, required this.kid});

  final TransactionSummary? summary;
  final bool kid;

  @override
  Widget build(BuildContext context) {
    if (kid) return const SizedBox.shrink();
    final envelopes = summary?.envelopes ?? [];
    if (envelopes.isEmpty) return const SizedBox.shrink();
    return LedgerCard(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(
            builder: (_) => const GoalsScreen(initialTab: 1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Expanded(
                child: SectionTitle(
                    eyebrow: 'Zarf özeti', title: 'Ay başı bütçen'),
              ),
              Icon(Icons.chevron_right),
            ],
          ),
          const SizedBox(height: 8),
          for (final envelope in envelopes.take(3))
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(
                children: [
                  Expanded(child: Text(envelope.label)),
                  Text(
                    '${formatAmount(envelope.spent)} / ${formatAmount(envelope.budget)}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

// --- Kid badges -------------------------------------------------------------------------------------

class _KidBadges extends StatelessWidget {
  const _KidBadges({
    required this.transactions,
    required this.summary,
    required this.goals,
  });

  final List<Transaction> transactions;
  final TransactionSummary? summary;
  final List<SavingGoal> goals;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hasReceipt =
        transactions.any((t) => t.source == 'receipt_ocr');
    final balance = summary == null
        ? 0
        : amountToKurus(summary!.income) - amountToKurus(summary!.expense);
    final hasAccumulation = goals.any((g) =>
        g.goalType == 'accumulation' &&
        amountToKurus(g.currentAmount) > 0);
    final hasHalf = goals.any((g) {
      if (g.status == 'completed') return true;
      final target = g.goalType == 'accumulation'
          ? double.tryParse(g.targetAmount ?? '0') ?? 0
          : double.tryParse(g.targetSpendingAmount) ?? 0;
      if (target <= 0) return false;
      final current = double.tryParse(g.currentAmount) ?? 0;
      return (current / target) * 100 >= 50;
    });
    return FutureBuilder<Set<String>>(
      future: AppState.startedLessons(),
      builder: (context, snapshot) {
        final lessonCount = snapshot.data?.length ?? 0;
        final earned = {
          'first_move': transactions.isNotEmpty,
          'receipt_hero': hasReceipt,
          'budget_warden': balance > 0,
          'goal_keeper': hasHalf,
          'piggy_filler': hasAccumulation,
          'lesson_curious': lessonCount > 0,
        };
        final earnedCount =
            earned.values.where((v) => v).length;
        return LedgerCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: SectionTitle(
                        eyebrow: 'Kazandığın rozetler',
                        title: 'Rozet rafın'),
                  ),
                  Text('$earnedCount/${kidBadges.length}',
                      style: const TextStyle(
                          fontWeight: FontWeight.w800)),
                ],
              ),
              const SizedBox(height: 10),
              GridView.count(
                crossAxisCount: 3,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: 0.95,
                children: [
                  for (final badge in kidBadges)
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: (earned[badge.id] ?? false)
                            ? scheme.primary.withValues(alpha: 0.12)
                            : scheme.surfaceContainerHighest
                                .withValues(alpha: 0.4),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: (earned[badge.id] ?? false)
                              ? scheme.primary
                              : scheme.outline.withValues(alpha: 0.5),
                        ),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            (earned[badge.id] ?? false)
                                ? Icons.verified
                                : Icons.lock_outline,
                            color: (earned[badge.id] ?? false)
                                ? scheme.primary
                                : scheme.outline,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            badge.title,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

// --- Onboarding tour ----------------------------------------------------------------------------------

class _TourDialog extends StatefulWidget {
  const _TourDialog();

  @override
  State<_TourDialog> createState() => _TourDialogState();
}

class _TourDialogState extends State<_TourDialog> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final step = tourSteps[_index];
    final last = _index == tourSteps.length - 1;
    return AlertDialog(
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          StampLabel(text: step.eyebrow),
          const SizedBox(height: 8),
          Text(step.title),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(step.body),
          const SizedBox(height: 12),
          Text('${_index + 1}/${tourSteps.length}',
              style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Atla'),
        ),
        if (_index > 0)
          TextButton(
            onPressed: () => setState(() => _index--),
            child: const Text('Geri'),
          ),
        FilledButton(
          onPressed: () {
            if (last) {
              Navigator.of(context).pop();
              return;
            }
            final tab = step.ctaTab;
            if (tab != null && tab < 4) {
              Navigator.of(context).pop();
              context.read<AppState>().requestTab(tab);
              return;
            }
            if (tab == 4) {
              Navigator.of(context).pop();
              Navigator.of(context).push(
                MaterialPageRoute(
                    builder: (_) => const LearnScreen()),
              );
              return;
            }
            setState(() => _index++);
          },
          child: Text(step.ctaLabel ?? (last ? 'Bitir' : 'İleri')),
        ),
      ],
    );
  }
}
