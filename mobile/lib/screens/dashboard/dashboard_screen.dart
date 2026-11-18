// Dashboard overview screen mirroring `dashboard-client.tsx` (overview mode),
// `InsightBanner.tsx`, `KidBadgesShelf.tsx`, `EmptyDashboardHero.tsx`,
// `SpendingChart.tsx`, and `BenchmarksCard.tsx` for both Adult & KidLite modes.

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/app_state.dart';
import '../../core/formatters.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../widgets/ledger_charts.dart';
import '../../widgets/ledger_primitives.dart';
import '../../widgets/monthly_share_sheet.dart';
import '../../widgets/notification_bell_sheet.dart';

const Map<String, int> _kHouseholdBenchmarksTl = <String, int>{
  'market': 4500,
  'fatura': 2200,
  'ulasim': 1800,
  'ulaşım': 1800,
  'okul': 1500,
  'egitim': 1500,
  'eğitim': 1500,
  'harclik': 900,
  'harçlık': 900,
  'yemek': 1600,
  'akaryakit': 1700,
  'akaryakıt': 1700,
  'telekom': 600,
  'ev': 3000,
  'eğlence': 700,
  'eglence': 700,
};

int? _matchBenchmarkTl(String categoryName) {
  final key = toTurkishLower(categoryName);
  if (_kHouseholdBenchmarksTl.containsKey(key)) {
    return _kHouseholdBenchmarksTl[key];
  }
  for (final entry in _kHouseholdBenchmarksTl.entries) {
    if (key.contains(entry.key)) return entry.value;
  }
  return null;
}

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  TransactionSummary? _summary;
  List<TransactionItem> _transactions = <TransactionItem>[];
  List<SavingGoal> _goals = <SavingGoal>[];
  List<ProactiveInsight> _insights = <ProactiveInsight>[];
  final Map<String, Timer> _dismissTimers = <String, Timer>{};
  int? _loadedRevision;
  bool _loading = true;
  bool _refreshingInsights = false;
  String? _error;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final state = AppStateScope.of(context);
    if (_loadedRevision != state.profileRevision) {
      _loadedRevision = state.profileRevision;
      _loadDashboard();
    }
  }

  @override
  void dispose() {
    for (final t in _dismissTimers.values) {
      t.cancel();
    }
    super.dispose();
  }

  Future<void> _loadDashboard() async {
    final state = AppStateScope.of(context);
    setState(() {
      _loading = true;
      _error = null;
    });

    // Non-fatal recurring materializer, same as web.
    try {
      await state.api.materializeRecurring();
    } catch (_) {}

    try {
      final results = await Future.wait<Object?>(<Future<Object?>>[
        state.api.getTransactionSummary(),
        state.api.listTransactions(limit: 100),
        state.api.listSavingGoals(),
        state.api.listInsights().catchError((_) => <ProactiveInsight>[]),
      ]);
      if (!mounted) return;
      setState(() {
        _summary = results[0] as TransactionSummary;
        _transactions = results[1] as List<TransactionItem>;
        _goals = results[2] as List<SavingGoal>;
        _insights = (results[3] as List<ProactiveInsight>)
            .where((ProactiveInsight item) => !item.isDismissed)
            .toList();
        _loading = false;
      });
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = err.toString();
      });
    }
  }

  Future<void> _refreshInsights() async {
    final state = AppStateScope.of(context);
    setState(() => _refreshingInsights = true);
    try {
      final updated = await state.api.refreshInsights();
      if (!mounted) return;
      setState(() {
        _insights = updated
            .where((ProactiveInsight item) => !item.isDismissed)
            .toList();
      });
    } catch (err) {
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(SnackBar(content: Text(err.toString())));
    } finally {
      if (mounted) setState(() => _refreshingInsights = false);
    }
  }

  void _dismissInsightWithUndo(ProactiveInsight target, int originalIndex) {
    final state = AppStateScope.of(context);
    setState(() {
      _insights = _insights
          .where((ProactiveInsight item) => item.id != target.id)
          .toList();
    });

    _dismissTimers[target.id]?.cancel();
    _dismissTimers[target.id] = Timer(const Duration(seconds: 5), () async {
      _dismissTimers.remove(target.id);
      try {
        await state.api.dismissInsight(target.id);
      } catch (_) {
        if (!mounted) return;
        setState(() {
          final copy = List<ProactiveInsight>.from(_insights);
          copy.insert(originalIndex.clamp(0, copy.length), target);
          _insights = copy;
        });
      }
    });

    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.clearSnackBars();
    messenger?.showSnackBar(
      SnackBar(
        content: const Text('Öneri gizlendi.'),
        duration: const Duration(seconds: 5),
        action: SnackBarAction(
          label: 'Geri al',
          onPressed: () {
            _dismissTimers.remove(target.id)?.cancel();
            if (!mounted) return;
            setState(() {
              final copy = List<ProactiveInsight>.from(_insights);
              copy.insert(originalIndex.clamp(0, copy.length), target);
              _insights = copy;
            });
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateScope.of(context);
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Padding(
        padding: const EdgeInsets.all(18),
        child: ErrorBanner(message: _error!, onRetry: _loadDashboard),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadDashboard,
      child: state.isKidMode
          ? _buildKidDashboard(context, state)
          : _buildAdultDashboard(context, state),
    );
  }

  // ===== KidLite Dashboard (`Mini Cüzdan`) =====

  Widget _buildKidDashboard(BuildContext context, AppState state) {
    final tokens = context.ledger;
    final summary = _summary;
    final incomeKurus = amountToKurus(summary?.income);
    final expenseKurus = amountToKurus(summary?.expense);
    final balanceKurus = amountToKurus(summary?.balance);
    final userName = state.effectiveUser?.name.split(' ').first ?? 'Arkadaşım';

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
      children: <Widget>[
        LedgerSheet(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const StampBadge(
                label: 'Kumbaranın özeti',
                icon: Icons.savings_rounded,
              ),
              const SizedBox(height: 10),
              Text(
                'Merhaba, $userName!',
                style: context.displayStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Harçlığını, küçük hedeflerini ve kumbara rozetlerini buradan takip edebilirsin.',
                style: TextStyle(
                  fontSize: 14,
                  color: tokens.mutedForeground,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  FilledButton.icon(
                    onPressed: () =>
                        state.navigateTo(AppDestination.transactions),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Hareket ekle'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => state.navigateTo(AppDestination.chat),
                    icon: const Icon(Icons.smart_toy_outlined, size: 18),
                    label: const Text('Koça sor'),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _KidBadgesShelf(
          transactions: _transactions,
          goals: _goals,
          startedLessonIds: state.startedLessonIds,
          incomeKurus: incomeKurus,
          expenseKurus: expenseKurus,
        ),
        const SizedBox(height: 14),
        CashEnvelopeCard(
          eyebrow: 'Gelen harçlık',
          value: formatKurus(incomeKurus),
          valueColor: tokens.primary,
          subtitle: 'Bu ay cüzdanına giren toplam tutar',
        ),
        const SizedBox(height: 10),
        CashEnvelopeCard(
          eyebrow: 'Harcanan',
          value: formatKurus(expenseKurus),
          valueColor: tokens.accentForeground,
          subtitle: 'Atıştırmalık, kırtasiye ve diğer harcamalar',
        ),
        const SizedBox(height: 10),
        CashEnvelopeCard(
          eyebrow: 'Kumbarada kalan',
          value: formatKurus(balanceKurus),
          valueColor: balanceKurus >= 0 ? tokens.primary : tokens.destructive,
          subtitle: balanceKurus >= 0
              ? 'Harika! Kumbaran artıda duruyor.'
              : 'Harcamalar harçlığı biraz geçmiş görünüyor.',
        ),
        if (_insights.isNotEmpty) ...<Widget>[
          const SizedBox(height: 14),
          _buildInsightsSection(context, state),
        ],
        const SizedBox(height: 14),
        ReceiptTapeCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const StampBadge(
                label: 'Koçun mini önerisi',
                icon: Icons.auto_awesome_rounded,
              ),
              const SizedBox(height: 8),
              Text(
                'Harçlığını 3 kavanoza bölmeyi denedin mi?',
                style: context.displayStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Harcama, birikim ve paylaşma kavanozlarını koçla birlikte konuşabilirsin.',
                style: TextStyle(fontSize: 13.5, color: tokens.mutedForeground),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: () {
                  state.sendPromptToChat(
                    message: 'Harçlığımı harcama, birikim ve paylaşma kavanozlarına nasıl bölebilirim?',
                    source: 'dashboard',
                    title: 'Üç kavanoz planı',
                  );
                },
                icon: const Icon(Icons.chat_bubble_outline_rounded, size: 17),
                label: const Text('Koçla konuş'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ===== Adult Dashboard (`Ev Defteri`) =====

  Widget _buildAdultDashboard(BuildContext context, AppState state) {
    final tokens = context.ledger;
    final summary = _summary;
    final periodLabel = summary != null
        ? formatMonthYearTR(summary.periodStart)
        : formatMonthKeyTR(toApiDateString(nowInIstanbul()).substring(0, 7));

    final incomeKurus = amountToKurus(summary?.income);
    final expenseKurus = amountToKurus(summary?.expense);
    final balanceKurus = amountToKurus(summary?.balance);
    final budgetedKurus = amountToKurus(summary?.budgetedMonth);
    final remainingBudgetKurus = amountToKurus(summary?.remainingBudget);
    final risky = summary?.riskyCategory;

    final activeGoals = _goals
        .where((SavingGoal g) => g.status == 'active')
        .toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
      children: <Widget>[
        LedgerSheet(
          showBinderHoles: true,
          padding: const EdgeInsets.fromLTRB(22, 18, 18, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  StampBadge(
                    label: periodLabel.isEmpty ? 'Aylık özet' : periodLabel,
                    icon: Icons.calendar_today_rounded,
                  ),
                  MonthlySummaryShareButton(summary: summary),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                'Aylık ev defteri',
                style: context.displayStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Gelir-gider dengesi, zarf limitleri, ay sonu tahmini ve koç uyarıları tek bakışta.',
                style: TextStyle(
                  fontSize: 13.5,
                  color: tokens.mutedForeground,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  FilledButton.icon(
                    onPressed: () =>
                        state.navigateTo(AppDestination.transactions),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('İşlem veya fiş ekle'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => state.navigateTo(AppDestination.chat),
                    icon: const Icon(Icons.forum_outlined, size: 17),
                    label: const Text('Koça sor'),
                  ),
                ],
              ),
            ],
          ),
        ),
        if (_transactions.isEmpty &&
            incomeKurus == 0 &&
            expenseKurus == 0) ...<Widget>[
          const SizedBox(height: 14),
          ReceiptTapeCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const StampBadge(
                  label: 'İlk adım',
                  icon: Icons.auto_awesome_rounded,
                ),
                const SizedBox(height: 8),
                Text(
                  'Ev defterin hazır — ilk kaydını ekleyelim',
                  style: context.displayStyle(fontSize: 22),
                ),
                const SizedBox(height: 4),
                Text(
                  'İlk maaş/gelir kaydını girebilir, market fişini kamerayla okutabilir veya koçtan 7 günlük zarf bütçesi isteyebilirsin.',
                  style: TextStyle(
                    fontSize: 13.5,
                    color: tokens.mutedForeground,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    FilledButton(
                      onPressed: () =>
                          state.navigateTo(AppDestination.transactions),
                      child: const Text('İlk işlemi ekle'),
                    ),
                    OutlinedButton(
                      onPressed: () {
                        state.sendPromptToChat(
                          message: 'Ailem için başlangıç zarf bütçesini nasıl kurmalıyım?',
                          source: 'dashboard',
                          title: 'Başlangıç bütçesi',
                        );
                      },
                      child: const Text('Koçla başla'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 14),
        _buildInsightsSection(context, state),
        const SizedBox(height: 14),
        // 5 KPI Cash Envelopes in responsive mobile layout.
        Row(
          children: <Widget>[
            Expanded(
              child: CashEnvelopeCard(
                eyebrow: 'Bu ay gelir',
                value: formatKurus(incomeKurus),
                valueColor: tokens.primary,
                trailing: TrendBadge(
                  percentValue: summary?.incomeChangePercent,
                ),
                onTap: () => state.navigateTo(AppDestination.incomeExpense),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: CashEnvelopeCard(
                eyebrow: 'Bu ay gider',
                value: formatKurus(expenseKurus),
                trailing: TrendBadge(
                  percentValue: summary?.expenseChangePercent,
                  invertGoodDirection: true,
                ),
                onTap: () => state.navigateTo(AppDestination.incomeExpense),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: <Widget>[
            Expanded(
              child: CashEnvelopeCard(
                eyebrow: 'Net bakiye',
                value: formatKurus(balanceKurus),
                valueColor: balanceKurus >= 0
                    ? tokens.primary
                    : tokens.destructive,
                subtitle: balanceKurus >= 0
                    ? 'Gelir giderden yüksek'
                    : 'Giderler geliri aşıyor',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: CashEnvelopeCard(
                eyebrow: 'Kalan zarf bütçesi',
                value: formatKurus(remainingBudgetKurus),
                subtitle: budgetedKurus > 0
                    ? 'Toplam zarf: ${formatKurus(budgetedKurus)}'
                    : 'Zarf tanımlamak için dokun',
                onTap: () => state.navigateTo(AppDestination.envelopes),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        CashEnvelopeCard(
          eyebrow: risky != null ? 'Dikkat isteyen zarf' : 'Aktif hedef sayısı',
          value: risky != null
              ? '${risky.categoryName} (${formatPlainPercentTR(risky.usedPercent)})'
              : '${activeGoals.length} aktif hedef',
          valueColor: risky != null ? tokens.destructive : tokens.primary,
          subtitle: risky != null
              ? 'Kalan limit: ${formatAmountString(risky.remaining)} / Bütçe: ${formatAmountString(risky.budget)}'
              : 'Birikim ve tasarruf hedeflerini açmak için dokun',
          onTap: () => risky != null
              ? state.selectEnvelope(risky.slug)
              : state.navigateTo(AppDestination.goals),
        ),
        if (summary != null && summary.envelopes.isNotEmpty) ...<Widget>[
          const SizedBox(height: 16),
          _BudgetEnvelopeBoard(envelopes: summary.envelopes),
        ],
        if (activeGoals.isNotEmpty) ...<Widget>[
          const SizedBox(height: 16),
          _GoalSliderSection(goals: activeGoals),
        ],
        if (summary != null) ...<Widget>[
          const SizedBox(height: 16),
          _MonthEndProjectionCard(summary: summary),
          const SizedBox(height: 16),
          _SpendingBreakdownCard(summary: summary),
          const SizedBox(height: 16),
          _BenchmarksCard(categoryTotals: summary.categoryTotals),
        ],
      ],
    );
  }

  Widget _buildInsightsSection(BuildContext context, AppState state) {
    final tokens = context.ledger;
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: tokens.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: tokens.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'PROAKTİF KOÇ UYARILARI',
                      style: context.eyebrowStyle(),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _insights.isEmpty
                          ? 'Şu an açık uyarı yok'
                          : '${_insights.length} güncel öneri',
                      style: context.displayStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              OutlinedButton.icon(
                onPressed: _refreshingInsights ? null : _refreshInsights,
                icon: _refreshingInsights
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.refresh_rounded, size: 16),
                label: const Text('Yenile'),
              ),
            ],
          ),
          if (_insights.isNotEmpty) ...<Widget>[
            const SizedBox(height: 10),
            ..._insights.take(3).toList().asMap().entries.map((
              MapEntry<int, ProactiveInsight> entry,
            ) {
              final idx = entry.key;
              final item = entry.value;
              final accentColor = switch (item.severity) {
                InsightSeverity.critical => tokens.destructive,
                InsightSeverity.warning => tokens.accent,
                InsightSeverity.info => tokens.primary,
              };
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Container(
                  padding: const EdgeInsets.all(13),
                  decoration: BoxDecoration(
                    color: accentColor.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: accentColor.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: StampBadge(
                                label: item.severity.bannerLabel,
                                color: accentColor,
                                tilted: false,
                              ),
                            ),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            tooltip: 'Gizle',
                            onPressed: () => _dismissInsightWithUndo(item, idx),
                            icon: const Icon(Icons.close_rounded, size: 18),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        item.title,
                        style: context.displayStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        item.content,
                        style: TextStyle(
                          fontSize: 13.5,
                          color: tokens.mutedForeground,
                          height: 1.42,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          onPressed: () =>
                              state.navigateTo(destinationForInsight(item)),
                          icon: const Icon(
                            Icons.arrow_forward_rounded,
                            size: 16,
                          ),
                          label: Text(item.actionLabel ?? 'İncele'),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ],
        ],
      ),
    );
  }
}

class _BudgetEnvelopeBoard extends StatelessWidget {
  const _BudgetEnvelopeBoard({required this.envelopes});

  final List<TransactionBudgetEnvelope> envelopes;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ledger;
    final state = AppStateScope.of(context);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: tokens.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: tokens.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text('ZARF BÜTÇESİ PANOSU', style: context.eyebrowStyle()),
                    const SizedBox(height: 2),
                    Text(
                      'Kategori zarfları (${envelopes.length})',
                      style: context.displayStyle(fontSize: 21),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: () => state.navigateTo(AppDestination.envelopes),
                child: const Text('Zarfları yönet'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ...envelopes.take(5).map((TransactionBudgetEnvelope env) {
            final used =
                double.tryParse(
                  (env.usedPercent ?? '0').replaceAll(',', '.'),
                ) ??
                0.0;
            final statusColor = switch (env.status) {
              'over' => tokens.destructive,
              'watch' => tokens.accent,
              _ => tokens.primary,
            };
            final statusLabel = switch (env.status) {
              'over' => 'Aşıldı',
              'watch' => 'İzleniyor',
              _ => 'Güvenli',
            };

            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: InkWell(
                borderRadius: BorderRadius.circular(15),
                onTap: () => state.selectEnvelope(env.slug),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: tokens.muted.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(15),
                    border: Border.all(color: tokens.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              env.categoryName,
                              style: const TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          StampBadge(
                            label: statusLabel,
                            color: statusColor,
                            tilted: false,
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: LinearProgressIndicator(
                          value: (used / 100.0).clamp(0.02, 1.0),
                          minHeight: 8,
                          backgroundColor: tokens.background,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            statusColor,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 12,
                        runSpacing: 4,
                        children: <Widget>[
                          Text(
                            'Harcanan: ${formatAmountString(env.spent)} / ${formatAmountString(env.budget)}',
                            style: TextStyle(
                              fontSize: 12,
                              color: tokens.mutedForeground,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            'Günlük güvenli: ${formatAmountString(env.safeDailyAmount)} (${env.daysLeftInMonth} gün)',
                            style: TextStyle(
                              fontSize: 12,
                              color: tokens.mutedForeground,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _GoalSliderSection extends StatelessWidget {
  const _GoalSliderSection({required this.goals});

  final List<SavingGoal> goals;

  double _goalPct(SavingGoal g) {
    final target = g.goalType == 'accumulation'
        ? amountToKurus(g.targetAmount)
        : amountToKurus(g.targetSpendingAmount);
    if (target <= 0) return 0;
    final current = amountToKurus(g.currentAmount);
    return ((current / target) * 100).clamp(0.0, 100.0);
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.ledger;
    final state = AppStateScope.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                'Aktif hedefler',
                style: context.displayStyle(fontSize: 21),
              ),
            ),
            TextButton(
              onPressed: () => state.navigateTo(AppDestination.goals),
              child: const Text('Tüm hedefler'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 138,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: goals.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (BuildContext context, int index) {
              final goal = goals[index];
              final pct = _goalPct(goal);
              final isAccum = goal.goalType == 'accumulation';

              return SizedBox(
                width: 245,
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () => state.selectGoal(goal.id),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: tokens.card,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: tokens.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: StampBadge(
                                  label: isAccum ? 'Birikim' : 'Tasarruf',
                                  color: isAccum
                                      ? tokens.primary
                                      : tokens.accentForeground,
                                  tilted: false,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '%${pct.round()}',
                              style: context.displayStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w900,
                                color: tokens.primary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          goal.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const Spacer(),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: LinearProgressIndicator(
                            value: (pct / 100).clamp(0.02, 1.0),
                            minHeight: 7,
                            backgroundColor: tokens.muted,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              isAccum ? tokens.primary : tokens.accent,
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          isAccum
                              ? '${formatAmountString(goal.currentAmount)} / ${formatAmountString(goal.targetAmount)}'
                              : 'Limit: ${formatAmountString(goal.targetSpendingAmount)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: tokens.mutedForeground,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _MonthEndProjectionCard extends StatelessWidget {
  const _MonthEndProjectionCard({required this.summary});

  final TransactionSummary summary;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ledger;
    final now = nowInIstanbul();
    final daysInMonth = DateTime.utc(now.year, now.month + 1, 0).day;
    final elapsedDays = math.max(1, now.day);

    final incomeKurus = amountToKurus(summary.income);
    final expenseKurus = amountToKurus(summary.expense);
    final dailyBurnKurus = (expenseKurus / elapsedDays).round();
    final projectedExpenseKurus = dailyBurnKurus * daysInMonth;
    final projectedNetKurus = incomeKurus - projectedExpenseKurus;

    return ReceiptTapeCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: StampBadge(
                    label: 'Ay sonu tahmini',
                    icon: Icons.auto_graph_rounded,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '$elapsedDays / $daysInMonth gün',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: tokens.mutedForeground,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Mevcut hızla tahmini gider: ${formatKurus(projectedExpenseKurus)}',
            style: context.displayStyle(
              fontSize: 21,
              fontWeight: FontWeight.w900,
              tabular: true,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Günlük ortalama harcama hızı ${formatKurus(dailyBurnKurus)}. Ay sonunda tahmini net bakiye: ${formatKurus(projectedNetKurus)}.',
            style: TextStyle(
              fontSize: 13.5,
              color: tokens.mutedForeground,
              height: 1.42,
            ),
          ),
        ],
      ),
    );
  }
}

class _SpendingBreakdownCard extends StatelessWidget {
  const _SpendingBreakdownCard({required this.summary});

  final TransactionSummary summary;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ledger;
    final slices = <LedgerSliceData>[];
    for (var i = 0; i < summary.categoryTotals.length; i++) {
      final item = summary.categoryTotals[i];
      final kurus = amountToKurus(item.amount);
      if (kurus <= 0) continue;
      slices.add(
        LedgerSliceData(
          label: item.categoryName,
          value: kurus.toDouble(),
          formattedAmount: formatKurus(kurus),
          formattedShare: formatPlainPercentTR(item.percentage),
          color: tokens.chartColor(i),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: tokens.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: tokens.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text('KATEGORİ DAĞILIMI', style: context.eyebrowStyle()),
          const SizedBox(height: 2),
          Text(
            'Bu ay nereye harcandı?',
            style: context.displayStyle(fontSize: 22),
          ),
          const SizedBox(height: 12),
          LedgerDonutChart(slices: slices),
        ],
      ),
    );
  }
}

class _BenchmarkRow {
  const _BenchmarkRow({
    required this.categoryName,
    required this.actualKurus,
    required this.benchmarkKurus,
    required this.deltaKurus,
    required this.deltaPercent,
  });

  final String categoryName;
  final int actualKurus;
  final int benchmarkKurus;
  final int deltaKurus;
  final double deltaPercent;
}

class _BenchmarksCard extends StatelessWidget {
  const _BenchmarksCard({required this.categoryTotals});

  final List<TransactionCategoryTotal> categoryTotals;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ledger;
    final rows = <_BenchmarkRow>[];

    for (final entry in categoryTotals) {
      final benchTl = _matchBenchmarkTl(entry.categoryName);
      if (benchTl == null) continue;
      final actualKurus = amountToKurus(entry.amount);
      if (actualKurus <= 0) continue;
      final benchmarkKurus = benchTl * 100;
      final deltaKurus = actualKurus - benchmarkKurus;
      final deltaPct = benchmarkKurus > 0
          ? (deltaKurus / benchmarkKurus) * 100.0
          : 0.0;
      rows.add(
        _BenchmarkRow(
          categoryName: entry.categoryName,
          actualKurus: actualKurus,
          benchmarkKurus: benchmarkKurus,
          deltaKurus: deltaKurus,
          deltaPercent: deltaPct,
        ),
      );
    }

    rows.sort(
      (_BenchmarkRow a, _BenchmarkRow b) =>
          b.deltaKurus.abs().compareTo(a.deltaKurus.abs()),
    );
    final topFour = rows.take(4).toList();
    if (topFour.isEmpty) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: tokens.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: tokens.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text('BENZER AİLELERE GÖRE', style: context.eyebrowStyle()),
                    const SizedBox(height: 2),
                    Text(
                      'Karşılaştırmalı kategori bandı',
                      style: context.displayStyle(fontSize: 21),
                    ),
                  ],
                ),
              ),
              const StampBadge(
                label: 'Yaklaşık değer',
                icon: Icons.info_outline_rounded,
                tilted: false,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Aşağıdaki rakamlar gerçek tüketici paneli verisi değildir; benzer büyüklükteki Türk aileleri için yaklaşık referans aralıklarıdır.',
            style: TextStyle(fontSize: 12, color: tokens.mutedForeground),
          ),
          const SizedBox(height: 12),
          ...topFour.map((_BenchmarkRow row) {
            final above = row.deltaKurus > 0;
            final exact = row.deltaKurus == 0;
            final maxVal = math.max(
              1,
              math.max(row.actualKurus, row.benchmarkKurus),
            );
            final actualFrac = (row.actualKurus / maxVal).clamp(0.03, 1.0);
            final benchFrac = (row.benchmarkKurus / maxVal).clamp(0.03, 1.0);
            final deltaColor = exact
                ? tokens.mutedForeground
                : (above ? tokens.destructive : tokens.primary);

            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: tokens.muted.withValues(alpha: 0.32),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: tokens.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            row.categoryName,
                            overflow: TextOverflow.ellipsis,
                            style: context.displayStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          exact
                              ? 'Eşit'
                              : '${above ? '+' : '-'}${row.deltaPercent.abs().round()}% (${formatKurus(row.deltaKurus.abs())})',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: deltaColor,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        Text('SEN', style: context.eyebrowStyle()),
                        Text(
                          formatKurus(row.actualKurus),
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: actualFrac,
                        minHeight: 7,
                        backgroundColor: tokens.background,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          tokens.primary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            'BENZER AİLE ORTALAMASI',
                            overflow: TextOverflow.ellipsis,
                            style: context.eyebrowStyle(),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          formatKurus(row.benchmarkKurus),
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: benchFrac,
                        minHeight: 7,
                        backgroundColor: tokens.background,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          tokens.accent,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _KidBadgesShelf extends StatelessWidget {
  const _KidBadgesShelf({
    required this.transactions,
    required this.goals,
    required this.startedLessonIds,
    required this.incomeKurus,
    required this.expenseKurus,
  });

  final List<TransactionItem> transactions;
  final List<SavingGoal> goals;
  final List<String> startedLessonIds;
  final int incomeKurus;
  final int expenseKurus;

  double _progressPct(SavingGoal g) {
    final target = g.goalType == 'accumulation'
        ? amountToKurus(g.targetAmount)
        : amountToKurus(g.targetSpendingAmount);
    if (target <= 0) return 0;
    return (amountToKurus(g.currentAmount) / target) * 100.0;
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.ledger;
    final hasReceipt = transactions.any(
      (TransactionItem t) => t.source == TransactionSource.receiptOcr,
    );
    final balanceKurus = incomeKurus - expenseKurus;
    final hasAccumProgress = goals.any(
      (SavingGoal g) =>
          g.goalType == 'accumulation' && amountToKurus(g.currentAmount) > 0,
    );
    final hasGoalAt50 = goals.any(
      (SavingGoal g) => g.status == 'completed' || _progressPct(g) >= 50,
    );

    final badges =
        <({String title, String detail, IconData icon, bool earned})>[
          (
            title: 'İlk hareket',
            detail: 'İlk işlemini kaydettin.',
            icon: Icons.auto_awesome_rounded,
            earned: transactions.isNotEmpty,
          ),
          (
            title: 'Fiş kahramanı',
            detail: 'Bir fişi taradın.',
            icon: Icons.receipt_long_rounded,
            earned: hasReceipt,
          ),
          (
            title: 'Bütçe denetçisi',
            detail: 'Bu ay kumbaran artıda.',
            icon: Icons.account_balance_wallet_rounded,
            earned: balanceKurus > 0,
          ),
          (
            title: 'Hedef bekçisi',
            detail: 'Bir hedefi yarıyı geçirdin.',
            icon: Icons.track_changes_rounded,
            earned: hasGoalAt50,
          ),
          (
            title: 'Kumbara dolduran',
            detail: 'Birikim hedefine katkı yaptın.',
            icon: Icons.savings_rounded,
            earned: hasAccumProgress,
          ),
          (
            title: 'Ders meraklısı',
            detail: 'İlk dersi açtın.',
            icon: Icons.menu_book_rounded,
            earned: startedLessonIds.isNotEmpty,
          ),
        ];

    final earnedCount = badges.where((b) => b.earned).length;

    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: tokens.card,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: tokens.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Text('KAZANDIĞIN ROZETLER', style: context.eyebrowStyle()),
              Text(
                '$earnedCount/${badges.length}',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: badges.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 1.05,
            ),
            itemBuilder: (BuildContext context, int index) {
              final badge = badges[index];
              return InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () {
                  ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                    SnackBar(
                      content: Text(
                        badge.earned
                            ? '${badge.title}: ${badge.detail}'
                            : 'Henüz kazanılmadı — ${badge.detail}',
                      ),
                    ),
                  );
                },
                child: Opacity(
                  opacity: badge.earned ? 1.0 : 0.62,
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: badge.earned
                          ? tokens.primary.withValues(alpha: 0.12)
                          : tokens.muted.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: badge.earned
                            ? tokens.primary.withValues(alpha: 0.5)
                            : tokens.border,
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        CircleAvatar(
                          radius: 17,
                          backgroundColor: badge.earned
                              ? tokens.primary
                              : tokens.background,
                          child: Icon(
                            badge.earned
                                ? badge.icon
                                : Icons.lock_outline_rounded,
                            size: 17,
                            color: badge.earned
                                ? tokens.primaryForeground
                                : tokens.mutedForeground,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          badge.title,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: context.displayStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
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
