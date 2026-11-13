import 'dart:math' as math;

import 'package:cuzdan_kocu/core/format/date_format.dart';
import 'package:cuzdan_kocu/core/format/money.dart';
import 'package:cuzdan_kocu/core/format/text_case.dart';
import 'package:cuzdan_kocu/core/models/finance_models.dart';
import 'package:cuzdan_kocu/core/models/misc_models.dart';

/// The goal rail shows at most this many goals and reads progress only for them.
const int dashboardGoalRailLimit = 6;

/// Envelope rows shown before the "Tüm zarfları göster" link.
const int dashboardEnvelopePreviewLimit = 4;

/// Undo window before a dismissed insight is sent to the server (web: 5 s toast).
const Duration dashboardInsightUndoWindow = Duration(seconds: 5);

/// Integer division rounded half up. Keeps money in kuruş; never touches double.
int divideRoundedKurus(int numerator, int denominator) {
  if (denominator == 0) return 0;
  return (numerator + denominator ~/ 2) ~/ denominator;
}

double clampFraction(double value) => math.min(math.max(value, 0.0), 1.0);

/// Parses an API percentage string (`"12.5"` or `"12,5"`). Null when absent or invalid.
double? dashboardParsePercent(String? raw) {
  if (raw == null || raw.trim().isEmpty) return null;
  return double.tryParse(raw.trim().replaceAll(',', '.'));
}

/// Turkish number with at most one decimal: `12,5`, `12`.
String dashboardTrNumber(double value) {
  final rounded = (value * 10).round() / 10;
  if (rounded == rounded.roundToDouble()) return rounded.toStringAsFixed(0);
  return rounded.toStringAsFixed(1).replaceAll('.', ',');
}

/// Plain percentage for category shares: `%12,5`.
String dashboardPlainPercent(String raw) {
  final parsed = dashboardParsePercent(raw);
  if (parsed == null) return '%$raw';
  return '%${dashboardTrNumber(parsed)}';
}

/// Envelope usage label: `%80 kullanıldı`, or `Hedef yok` without a budget.
String dashboardUsedPercentLabel(String? raw) {
  final parsed = dashboardParsePercent(raw);
  if (parsed == null) return 'Hedef yok';
  return '%${dashboardTrNumber(parsed)} kullanıldı';
}

/// `Mayıs 2026` for a summary period start. Datetimes are read in Istanbul time.
String dashboardPeriodLabel(String periodStart) {
  final parsed = tryParseApi(periodStart);
  if (parsed == null) return '';
  final isDateOnly = !periodStart.contains('T');
  final wall = isDateOnly ? parsed : toIstanbulWallClock(parsed);
  return monthLabel(DateTime(wall.year, wall.month));
}

/// Where the month-end projection stands (web: MonthEndProjection). Kuruş only.
class DashboardMonthForecast {
  const DashboardMonthForecast({
    required this.elapsedDays,
    required this.daysInMonth,
    required this.daysLeft,
    required this.currentExpense,
    required this.projectedExpense,
    required this.safeDaily,
    required this.budgetedMonth,
  });

  factory DashboardMonthForecast.from(TransactionSummary summary, DateTime today) {
    final elapsed = math.max(today.day, 1);
    final daysInMonth = DateTime(today.year, today.month + 1, 0).day;
    final daysLeft = math.max(daysInMonth - elapsed, 0);
    final current = Money.fromApi(summary.expense);
    final remaining = Money.fromApi(summary.remainingBudget);
    return DashboardMonthForecast(
      elapsedDays: elapsed,
      daysInMonth: daysInMonth,
      daysLeft: daysLeft,
      currentExpense: current,
      projectedExpense: divideRoundedKurus(current * daysInMonth, elapsed),
      safeDaily: daysLeft > 0 ? math.max(0, divideRoundedKurus(remaining, daysLeft)) : 0,
      budgetedMonth: Money.fromApi(summary.budgetedMonth),
    );
  }

  final int elapsedDays;
  final int daysInMonth;
  final int daysLeft;
  final int currentExpense;
  final int projectedExpense;
  final int safeDaily;
  final int budgetedMonth;

  bool get exceedsBudget => budgetedMonth > 0 && projectedExpense > budgetedMonth;
}

/// Anonymised "average household" reference values in whole TL (web: BenchmarksCard).
/// Illustrative only; the UI labels them as approximate.
const Map<String, int> _householdBenchmarksTl = <String, int>{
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

/// Exact key first, then the first benchmark key contained in the category name.
int? benchmarkTlFor(String categoryName) {
  final key = lowerTr(categoryName.trim());
  final exact = _householdBenchmarksTl[key];
  if (exact != null) return exact;
  for (final entry in _householdBenchmarksTl.entries) {
    if (key.contains(entry.key)) return entry.value;
  }
  return null;
}

class DashboardBenchmarkRow {
  const DashboardBenchmarkRow({
    required this.categoryName,
    required this.actualKurus,
    required this.benchmarkKurus,
  });

  final String categoryName;
  final int actualKurus;
  final int benchmarkKurus;

  int get deltaKurus => actualKurus - benchmarkKurus;

  double get deltaPercent => benchmarkKurus > 0 ? deltaKurus * 100 / benchmarkKurus : 0;
}

/// Up to four categories with a benchmark, biggest gap first.
List<DashboardBenchmarkRow> dashboardBenchmarkRows(List<TransactionCategoryTotal> totals) {
  final rows = <DashboardBenchmarkRow>[];
  for (final entry in totals) {
    final benchmarkTl = benchmarkTlFor(entry.categoryName);
    if (benchmarkTl == null) continue;
    final actual = Money.fromApi(entry.amount);
    if (actual <= 0) continue;
    rows.add(
      DashboardBenchmarkRow(
        categoryName: entry.categoryName,
        actualKurus: actual,
        benchmarkKurus: benchmarkTl * 100,
      ),
    );
  }
  rows.sort((first, second) => second.deltaKurus.abs().compareTo(first.deltaKurus.abs()));
  return rows.take(4).toList(growable: false);
}

/// Top categories by spend, biggest first (web: MonthlySummaryShareCard).
List<TransactionCategoryTotal> dashboardTopCategories(
  List<TransactionCategoryTotal> totals, {
  int limit = 3,
}) {
  final sorted = List<TransactionCategoryTotal>.of(totals)
    ..sort((first, second) => Money.fromApi(second.amount).compareTo(Money.fromApi(first.amount)));
  return sorted.take(limit).toList(growable: false);
}

int _envelopePriority(TransactionBudgetEnvelope envelope) {
  if (envelope.status == 'over') return 0;
  if (envelope.status == 'watch') return 1;
  if (envelope.isSavingsGoal) return 2;
  return 3;
}

/// Funded envelopes (budget > 0), most urgent first, API order for ties.
List<TransactionBudgetEnvelope> dashboardOrderedEnvelopes(
  List<TransactionBudgetEnvelope> envelopes,
) {
  final funded = envelopes
      .where((envelope) => Money.fromApi(envelope.budget) > 0)
      .toList(growable: false);
  final order = List<int>.generate(funded.length, (index) => index)
    ..sort((first, second) {
      final byPriority = _envelopePriority(funded[first]).compareTo(
        _envelopePriority(funded[second]),
      );
      return byPriority != 0 ? byPriority : first.compareTo(second);
    });
  return <TransactionBudgetEnvelope>[for (final index in order) funded[index]];
}

/// Monthly totals of active recurring entries (web: "Tekrarlayan net").
class DashboardRecurringTotals {
  const DashboardRecurringTotals({required this.incomeKurus, required this.expenseKurus});

  factory DashboardRecurringTotals.from(List<Subscription> subscriptions) {
    var income = 0;
    var expense = 0;
    for (final subscription in subscriptions) {
      if (!subscription.isActive) continue;
      final monthly = Money.fromApi(subscription.monthlyEquivalent);
      if (subscription.type == 'income') {
        income += monthly;
      } else if (subscription.type == 'expense') {
        expense += monthly;
      }
    }
    return DashboardRecurringTotals(incomeKurus: income, expenseKurus: expense);
  }

  final int incomeKurus;
  final int expenseKurus;

  int get netKurus => incomeKurus - expenseKurus;
}

/// A saving goal counts as "half way" when completed or at least 50% (web: progressPercent).
bool goalReachedHalf(SavingGoal goal) {
  if (goal.status == 'completed') return true;
  final target = goal.isAccumulation
      ? Money.tryFromApi(goal.targetAmount) ?? 0
      : Money.fromApi(goal.targetSpendingAmount);
  if (target <= 0) return false;
  return Money.fromApi(goal.currentAmount) * 100 >= target * 50;
}

class DashboardBadge {
  const DashboardBadge({
    required this.id,
    required this.title,
    required this.detail,
    required this.earned,
  });

  final String id;
  final String title;
  final String detail;
  final bool earned;
}

/// Kid rewards, computed from the same data as the web KidBadgesShelf.
List<DashboardBadge> dashboardKidBadges({
  required List<Transaction> transactions,
  required List<SavingGoal> goals,
  required int incomeKurus,
  required int expenseKurus,
  required int startedLessons,
}) {
  return <DashboardBadge>[
    DashboardBadge(
      id: 'first_move',
      title: 'İlk hareket',
      detail: 'İlk işlemini kaydettin.',
      earned: transactions.isNotEmpty,
    ),
    DashboardBadge(
      id: 'receipt_hero',
      title: 'Fiş kahramanı',
      detail: 'Bir fişi taradın.',
      earned: transactions.any((transaction) => transaction.isFromReceipt),
    ),
    DashboardBadge(
      id: 'budget_warden',
      title: 'Bütçe denetçisi',
      detail: 'Bu ay kumbaran artıda.',
      earned: incomeKurus - expenseKurus > 0,
    ),
    DashboardBadge(
      id: 'goal_keeper',
      title: 'Hedef bekçisi',
      detail: 'Bir hedefi yarıyı geçirdin.',
      earned: goals.any(goalReachedHalf),
    ),
    DashboardBadge(
      id: 'piggy_filler',
      title: 'Kumbara dolduran',
      detail: 'Birikim hedefine katkı yaptın.',
      earned: goals.any(
        (goal) => goal.isAccumulation && Money.fromApi(goal.currentAmount) > 0,
      ),
    ),
    DashboardBadge(
      id: 'lesson_curious',
      title: 'Ders meraklısı',
      detail: 'İlk dersi açtın.',
      earned: startedLessons > 0,
    ),
  ];
}

String dashboardInsightSeverityLabel(String severity) => switch (severity) {
  'warning' => 'Dikkat',
  'critical' => 'Öncelikli uyarı',
  _ => 'Proaktif koç',
};

/// Where an insight's own action leads (web: insightHref). Defaults to the Panel.
String dashboardInsightRoute(ProactiveInsight insight) {
  final label = insight.actionLabel;
  if (insight.insightType == 'upcoming_recurring' || (label?.contains('Tekrar') ?? false)) {
    return '/transactions';
  }
  if (insight.insightType == 'receipt_activity' ||
      (label != null && lowerTr(label).contains('fiş'))) {
    return '/transactions';
  }
  if (label?.contains('İşlem') ?? false) return '/transactions';
  return '/dashboard';
}

bool dashboardInsightIsOverspend(ProactiveInsight insight) =>
    insight.insightType == 'spending_spike' || insight.insightType == 'category_overspending';

/// Insight types that get a "Plan çıkar" chat handoff (web: wantsPlan).
bool dashboardInsightWantsPlan(ProactiveInsight insight) {
  final type = insight.insightType;
  return type == 'monthly_status' ||
      type == 'savings_opportunity' ||
      type == 'goal_at_risk_critical' ||
      dashboardInsightIsOverspend(insight);
}

/// The plan prompt sent to the coach when "Plan çıkar" is tapped (web: handleStartSmartPlan).
const String dashboardSmartPlanPrompt =
    'Akıllı hedef planı çıkar. Son harcamalarıma bakıp nereden kısabileceğimi ve hangi birikim hedefini açabileceğimi öner.';

/// Plain-text monthly summary, line for line with the web share card.
String dashboardShareText(TransactionSummary summary) {
  final period = dashboardPeriodLabel(summary.periodStart);
  final income = Money.fromApi(summary.income);
  final expense = Money.fromApi(summary.expense);
  final balance = Money.fromApi(summary.balance);
  final top = dashboardTopCategories(summary.categoryTotals);
  final lines = <String>[
    '$period — Cüzdan Koçu özeti',
    'Gelir: ${Money.formatKurus(income)}',
    'Gider: ${Money.formatKurus(expense)}',
    'Net: ${Money.formatKurus(balance)}',
  ];
  if (income > 0) {
    lines.add('Tasarruf oranı: %${(balance * 100 / income + 0.5).floor()}');
  }
  if (top.isNotEmpty) {
    final biggest = top.first;
    lines.add(
      'En yüksek kategori: ${biggest.categoryName} — ${Money.formatApi(biggest.amount)}',
    );
    lines.add('Top kategoriler:');
    for (final item in top) {
      lines.add(
        '• ${item.categoryName}: ${Money.formatApi(item.amount)} (${dashboardPlainPercent(item.percentage)})',
      );
    }
  }
  return lines.join('\n');
}
