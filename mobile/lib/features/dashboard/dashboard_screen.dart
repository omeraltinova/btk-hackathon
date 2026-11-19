import 'dart:async';
import 'dart:math' as math;

import 'package:cuzdan_kocu/core/theme/app_colors.dart';
import 'package:cuzdan_kocu/core/utils/format.dart';
import 'package:cuzdan_kocu/core/widgets/ledger_surfaces.dart';
import 'package:cuzdan_kocu/core/widgets/onboarding_tour.dart';
import 'package:cuzdan_kocu/features/dashboard/widgets/benchmarks_card.dart';
import 'package:cuzdan_kocu/features/dashboard/widgets/dashboard_subtabs.dart';
import 'package:cuzdan_kocu/features/dashboard/widgets/insight_banner_card.dart';
import 'package:cuzdan_kocu/features/dashboard/widgets/kid_badges_shelf.dart';
import 'package:cuzdan_kocu/features/dashboard/widgets/month_end_projection_card.dart';
import 'package:cuzdan_kocu/features/dashboard/widgets/monthly_summary_share_sheet.dart';
import 'package:cuzdan_kocu/features/dashboard/widgets/spending_donut_chart.dart';
import 'package:cuzdan_kocu/models/finance_models.dart';
import 'package:cuzdan_kocu/models/goal_models.dart';
import 'package:cuzdan_kocu/state/auth_controller.dart';
import 'package:cuzdan_kocu/state/core_providers.dart';
import 'package:cuzdan_kocu/state/dashboard_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  Timer? _tourTimer;
  bool _tourChecked = false;

  @override
  void initState() {
    super.initState();
    _scheduleOnboardingCheck();
  }

  @override
  void dispose() {
    _tourTimer?.cancel();
    super.dispose();
  }

  void _scheduleOnboardingCheck() {
    if (_tourChecked) return;
    _tourChecked = true;
    final isKid = ref.read(isKidModeProvider);
    if (isKid) return;
    final store = ref.read(localStoreProvider);
    if (store.readOnboardingStatus() != null) return;
    _tourTimer = Timer(const Duration(milliseconds: 600), () {
      if (!mounted || ref.read(isKidModeProvider)) return;
      showDialog<void>(
        context: context,
        barrierDismissible: true,
        builder: (_) => OnboardingTourDialog(
          onFinished: (reason) => store.writeOnboardingStatus(reason),
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final dash = ref.watch(dashboardProvider);
    final isKid = ref.watch(isKidModeProvider);
    final summary = dash.summary;

    final monthlyIncome = summary != null
        ? amountToKurus(summary.income)
        : _fallbackMonthTotal(dash.transactions, 'income');
    final monthlyExpense = summary != null
        ? amountToKurus(summary.expense)
        : _fallbackMonthTotal(dash.transactions, 'expense');
    final monthlyBalance = summary != null
        ? amountToKurus(summary.balance)
        : monthlyIncome - monthlyExpense;

    final isEmpty =
        !dash.isLoading &&
        dash.transactions.isEmpty &&
        dash.subscriptions.isEmpty;

    return RefreshIndicator(
      onRefresh: () => ref.read(dashboardProvider.notifier).load(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
        children: <Widget>[
          const DashboardSubtabs(activeRoute: '/dashboard'),
          const SizedBox(height: 14),
          if (dash.error != null) ...<Widget>[
            ErrorCallout(message: dash.error!),
            const SizedBox(height: 12),
          ],
          if (isKid)
            _KidDashboardHero(
              incomeKurus: monthlyIncome,
              expenseKurus: monthlyExpense,
              transactions: dash.transactions,
              goals: dash.allGoals,
            )
          else
            const _AdultDashboardHero(),
          const SizedBox(height: 14),
          const InsightBannerCard(),
          if (isEmpty) ...<Widget>[
            const SizedBox(height: 14),
            _EmptyDashboardHero(isKid: isKid),
          ],
          const SizedBox(height: 14),
          if (isKid)
            _KidKpiStrip(
              incomeKurus: monthlyIncome,
              expenseKurus: monthlyExpense,
              balanceKurus: monthlyBalance,
            )
          else
            _AdultKpiGrid(dash: dash, summary: summary),
          const SizedBox(height: 16),
          if (isKid)
            const _KidCoachTipCard()
          else ...<Widget>[
            _BudgetEnvelopeBoard(summary: summary),
            const SizedBox(height: 14),
            _GoalRailCard(
              goals: dash.activeGoals,
              progressById: dash.goalProgressById,
              isLoading: dash.isLoading,
            ),
            const SizedBox(height: 14),
            MonthEndProjectionCard(summary: summary),
            const SizedBox(height: 12),
            MonthlySummaryShareButton(summary: summary),
            const SizedBox(height: 14),
            _SummaryStatusCard(summary: summary),
            const SizedBox(height: 14),
            SpendingDonutChart(summary: summary),
            if (summary != null &&
                summary.categoryTotals.isNotEmpty) ...<Widget>[
              const SizedBox(height: 14),
              BenchmarksCard(categoryTotals: summary.categoryTotals),
            ],
          ],
        ],
      ),
    );
  }

  int _fallbackMonthTotal(List<TransactionModel> list, String type) {
    final nowKey = istanbulMonthKey(DateTime.now().toUtc().toIso8601String());
    return list
        .where(
          (t) => t.type == type && istanbulMonthKey(t.occurredAt) == nowKey,
        )
        .fold<int>(0, (sum, t) => sum + amountToKurus(t.amount));
  }
}

class _AdultDashboardHero extends StatelessWidget {
  const _AdultDashboardHero();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return LedgerSheet(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const StampLabel(text: 'Gerçek veri defteri'),
          const SizedBox(height: 12),
          Text(
            'Bütçe sayfası artık kategorili.',
            style: Theme.of(context).textTheme.displaySmall,
          ),
          const SizedBox(height: 8),
          Text(
            'Özet burada kalır; tek seferlik işlem, tekrarlayan kayıt ve fiş tarama aynı İşlemler ekranından yönetilir. Böylece kayıt ekleme akışı tek yerde kalır.',
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(color: c.mutedForeground),
          ),
        ],
      ),
    );
  }
}

class _KidDashboardHero extends StatelessWidget {
  const _KidDashboardHero({
    required this.incomeKurus,
    required this.expenseKurus,
    required this.transactions,
    required this.goals,
  });

  final int incomeKurus;
  final int expenseKurus;
  final List<TransactionModel> transactions;
  final List<SavingGoalModel> goals;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return LedgerSheet(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const StampLabel(
            text: 'Kumbaranın özeti',
            icon: LucideIcons.piggyBank,
          ),
          const SizedBox(height: 10),
          Text(
            'Merhaba! Cüzdanın bugün nasıl görünüyor?',
            style: Theme.of(context).textTheme.headlineMedium
                ?.copyWith(color: c.primary, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 14),
          Row(
            children: <Widget>[
              Expanded(
                child: LedgerCard(
                  padding: const EdgeInsets.all(12),
                  backgroundColor: c.card.withValues(alpha: 0.85),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Bu ay kumbarana giren',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 4),
                      MoneyText(
                        formatKurus(incomeKurus),
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(
                              color: c.primary,
                              fontWeight: FontWeight.w900,
                            ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: LedgerCard(
                  padding: const EdgeInsets.all(12),
                  backgroundColor: c.card.withValues(alpha: 0.85),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Bu ay kumbarandan çıkan',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 4),
                      MoneyText(
                        formatKurus(expenseKurus),
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(
                              color: c.foreground,
                              fontWeight: FontWeight.w900,
                            ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Yeni bir harçlık ya da gider eklemek için aşağıdaki Hareketler kartını kullanabilirsin.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 14),
          KidBadgesShelf(
            transactions: transactions,
            goals: goals,
            incomeKurus: incomeKurus,
            expenseKurus: expenseKurus,
          ),
        ],
      ),
    );
  }
}

class _EmptyDashboardHero extends StatelessWidget {
  const _EmptyDashboardHero({required this.isKid});

  final bool isKid;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return LedgerCard(
      backgroundColor: c.primary.withValues(alpha: 0.06),
      borderColor: c.primary.withValues(alpha: 0.38),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          StampLabel(
            text: isKid ? 'Hoş geldin' : 'Yeni başlangıç',
            icon: LucideIcons.sparkles,
          ),
          const SizedBox(height: 10),
          Text(
            isKid
                ? 'Kumbara burada başlıyor!'
                : 'Cüzdan Koçu seni dinlemeye hazır. Hadi ilk veriyi girelim.',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 6),
          Text(
            isKid
                ? 'İlk harçlığını veya bir alışverişini ekle, kumbaran hemen şekillenmeye başlar.'
                : 'Bir işlem, bir fiş ya da sohbette tek soru — koç o veriden başlayarak senin için harcamayı kategorize eder ve proaktif notlar üretir.',
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(color: c.mutedForeground),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              FilledButton.icon(
                onPressed: () => context.go('/transactions'),
                icon: const Icon(LucideIcons.plus, size: 16),
                label: Text(isKid ? 'Hareket ekle' : 'İşlem ekle'),
              ),
              if (!isKid)
                FilledButton.tonalIcon(
                  style: FilledButton.styleFrom(
                    backgroundColor: c.secondary,
                    foregroundColor: c.secondaryForeground,
                  ),
                  onPressed: () => context.go('/transactions'),
                  icon: const Icon(LucideIcons.receiptText, size: 16),
                  label: const Text('Fiş tara'),
                ),
              OutlinedButton.icon(
                onPressed: () => context.go('/chat'),
                icon: const Icon(LucideIcons.messageSquare, size: 16),
                label: Text(isKid ? 'Koça sor' : 'Sohbette sor'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _KidKpiStrip extends StatelessWidget {
  const _KidKpiStrip({
    required this.incomeKurus,
    required this.expenseKurus,
    required this.balanceKurus,
  });

  final int incomeKurus;
  final int expenseKurus;
  final int balanceKurus;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: _KpiEnvelopeTile(
                title: 'Bu ay biriktirdiğin',
                value: formatKurus(incomeKurus),
                subtitle: 'Harçlık ve hediye toplamı',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _KpiEnvelopeTile(
                title: 'Bu ay harcadığın',
                value: formatKurus(expenseKurus),
                subtitle: 'Alışveriş ve eğlence',
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        _KpiEnvelopeTile(
          title: 'Cüzdanda kalan',
          value: formatKurus(balanceKurus),
          subtitle: 'Biriktirebileceğin tutar',
        ),
      ],
    );
  }
}

class _AdultKpiGrid extends StatelessWidget {
  const _AdultKpiGrid({required this.dash, required this.summary});

  final DashboardState dash;
  final TransactionSummary? summary;

  @override
  Widget build(BuildContext context) {
    final risky = summary?.riskyCategory;
    return Column(
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: _KpiEnvelopeTile(
                title: 'Bu ay bütçelenen',
                value: formatKurus(
                  amountToKurus(summary?.budgetedMonth ?? '0'),
                ),
                subtitle: 'Zarf limitlerinin toplamı',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _KpiEnvelopeTile(
                title: 'Bu ay harcanan',
                value: formatKurus(amountToKurus(summary?.spentMonth ?? '0')),
                subtitle: 'Toplam aylık gider',
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: <Widget>[
            Expanded(
              child: _KpiEnvelopeTile(
                title: 'Kalan bütçe',
                value: formatKurus(
                  amountToKurus(summary?.remainingBudget ?? '0'),
                ),
                subtitle: 'Ay sonuna kadar kullanılabilir',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _KpiEnvelopeTile(
                title: 'Tekrarlayan net',
                value: formatKurus(dash.recurringMonthlyNetTotal),
                subtitle:
                    'Gelir ${formatKurus(dash.recurringMonthlyIncomeTotal)} / gider ${formatKurus(dash.recurringMonthlyExpenseTotal)}',
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        _KpiEnvelopeTile(
          title: 'Riskli kategori',
          value: risky?.label ?? 'Riskli zarf yok',
          subtitle: risky != null
              ? '${formatKurus(amountToKurus(risky.spent))} / ${formatKurus(amountToKurus(risky.budget))}'
              : 'Bütçe aşımı görünmüyor',
          highlightDestructive: risky != null,
          onTap: risky != null
              ? () => context.go('/goals?zarf=${risky.slug}')
              : () => context.go('/goals?sekme=zarflar'),
        ),
      ],
    );
  }
}

class _KpiEnvelopeTile extends StatelessWidget {
  const _KpiEnvelopeTile({
    required this.title,
    required this.value,
    required this.subtitle,
    this.highlightDestructive = false,
    this.onTap,
  });

  final String title;
  final String value;
  final String subtitle;
  final bool highlightDestructive;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return CashEnvelopeCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(title, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 6),
          MoneyText(
            value,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w900,
              color: highlightDestructive ? c.destructive : c.foreground,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            subtitle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(fontSize: 11.5),
          ),
        ],
      ),
    );
  }
}

class _KidCoachTipCard extends StatelessWidget {
  const _KidCoachTipCard();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return LedgerSheet(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const StampLabel(
            text: 'Koçun mini önerisi',
            icon: LucideIcons.sparkles,
          ),
          const SizedBox(height: 10),
          Text(
            'Para biriktirmek aslında oyun gibi.',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 6),
          Text(
            'Bir sonraki harçlığında kumbaranın için küçük bir hedef seçmek ister misin? Koç sekmesinden sorabilirsin.',
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(color: c.mutedForeground),
          ),
          const SizedBox(height: 14),
          FilledButton(
            onPressed: () => context.go('/chat'),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text('Koçla sohbet et'),
                SizedBox(width: 8),
                Icon(LucideIcons.arrowRight, size: 16),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BudgetEnvelopeBoard extends StatelessWidget {
  const _BudgetEnvelopeBoard({required this.summary});

  final TransactionSummary? summary;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final all = (summary?.envelopes ?? const <TransactionBudgetEnvelope>[])
        .where((e) => amountToKurus(e.budget) > 0)
        .toList();

    int rank(TransactionBudgetEnvelope env) {
      if (env.status == 'over') return 0;
      if (env.status == 'watch') return 1;
      if (env.isSavingsGoal) return 2;
      return 3;
    }

    final indexed = all.asMap().entries.toList()
      ..sort((a, b) {
        final r = rank(a.value).compareTo(rank(b.value));
        return r != 0 ? r : a.key.compareTo(b.key);
      });
    final sorted = indexed.map((e) => e.value).toList();
    final visible = sorted.take(4).toList();
    final hiddenCount = math.max(0, sorted.length - visible.length);
    final savingsEnv = sorted.where((e) => e.isSavingsGoal).firstOrNull;

    return LedgerSheet(
      showBinderHoles: false,
      padding: const EdgeInsets.all(18),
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
                      'ZARF ÖZETİ',
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Aylık sınırlar kısa görünümde',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                  ],
                ),
              ),
              if (savingsEnv != null)
                ActiveBadge(
                  text:
                      'Birikim ${formatKurus(amountToKurus(savingsEnv.budget))}',
                  icon: LucideIcons.piggyBank,
                  backgroundColor: c.card,
                  foregroundColor: c.primary,
                  borderColor: c.border,
                ),
            ],
          ),
          const SizedBox(height: 14),
          if (visible.isEmpty)
            Text(
              'Zarf verisi oluşunca burada kısa bir liste görünür.',
              style: Theme.of(context).textTheme.bodySmall,
            )
          else ...<Widget>[
            for (var i = 0; i < visible.length; i++) ...<Widget>[
              _EnvelopeMiniRow(envelope: visible[i]),
              if (i < visible.length - 1) const SizedBox(height: 10),
            ],
            const SizedBox(height: 12),
            FilledButton.tonal(
              style: FilledButton.styleFrom(
                backgroundColor: c.secondary,
                foregroundColor: c.secondaryForeground,
              ),
              onPressed: () => context.go('/goals?sekme=zarflar'),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    hiddenCount > 0
                        ? 'Tüm zarfları göster (+$hiddenCount)'
                        : 'Tüm zarfları göster',
                  ),
                  const SizedBox(width: 6),
                  const Icon(LucideIcons.arrowRight, size: 15),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _EnvelopeMiniRow extends StatelessWidget {
  const _EnvelopeMiniRow({required this.envelope});
  final TransactionBudgetEnvelope envelope;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final budget = amountToKurus(envelope.budget);
    final spent = amountToKurus(envelope.spent);
    final remaining = amountToKurus(envelope.remaining);
    final progress = budget > 0 ? (spent / budget).clamp(0.0, 1.0) : 0.0;

    final (statusText, statusColor) = envelope.isSavingsGoal
        ? ('Birikim', c.primary)
        : switch (envelope.status) {
            'over' => ('Aşıldı', c.destructive),
            'watch' => ('Dikkat', c.accentForeground),
            _ => ('Rahat', c.mutedForeground),
          };

    final barColor = envelope.isSavingsGoal
        ? c.primary
        : switch (envelope.status) {
            'over' => c.destructive,
            'watch' => c.accent,
            _ => c.mutedForeground,
          };

    return LedgerCard(
      padding: const EdgeInsets.all(13),
      backgroundColor: c.card.withValues(alpha: 0.92),
      onTap: () => context.go('/goals?zarf=${envelope.slug}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Row(
                  children: <Widget>[
                    Flexible(
                      child: Text(
                        envelope.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: statusColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        statusText,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          fontSize: 10,
                          color: statusColor,
                          letterSpacing: 0.3,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  Text(
                    'Kalan',
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(fontSize: 10.5),
                  ),
                  MoneyText(
                    formatKurus(remaining),
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w900,
                      color: remaining < 0 ? c.destructive : c.foreground,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 7,
              backgroundColor: c.muted,
              valueColor: AlwaysStoppedAnimation<Color>(barColor),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '${envelope.usedPercent != null ? '${formatPlainPercentTR(envelope.usedPercent)} kullanıldı' : 'Hedef yok'} · Bütçe ${formatKurus(budget)} · ${envelope.isSavingsGoal ? 'Günlük hedef' : 'Güvenli günlük'} ${formatKurus(amountToKurus(envelope.safeDailyAmount))}',
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(fontSize: 11.5),
          ),
        ],
      ),
    );
  }
}

class _GoalRailCard extends StatelessWidget {
  const _GoalRailCard({
    required this.goals,
    required this.progressById,
    required this.isLoading,
  });

  final List<SavingGoalModel> goals;
  final Map<String, SavingGoalProgressModel> progressById;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final visible = goals.take(6).toList();
    final hidden = math.max(0, goals.length - visible.length);

    return LedgerSheet(
      showBinderHoles: false,
      padding: const EdgeInsets.all(18),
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
                      'HEDEF RAYI',
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Birikim ve tasarruf',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                  ],
                ),
              ),
              FilledButton.tonal(
                style: FilledButton.styleFrom(
                  backgroundColor: c.secondary,
                  foregroundColor: c.secondaryForeground,
                  minimumSize: const Size(0, 36),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                ),
                onPressed: () => context.go('/goals'),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text('Hedefleri aç'),
                    SizedBox(width: 4),
                    Icon(LucideIcons.arrowRight, size: 14),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (isLoading && visible.isEmpty)
            Row(
              children: <Widget>[
                SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: c.primary,
                  ),
                ),
                const SizedBox(width: 8),
                const Text('Hedefler yükleniyor.'),
              ],
            )
          else if (visible.isEmpty)
            Text(
              'Aktif hedef yok. Birikim veya tasarruf hedefi eklediğinde burada kayan liste görünür.',
              style: Theme.of(context).textTheme.bodySmall,
            )
          else
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: visible.length + (hidden > 0 ? 1 : 0),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                childAspectRatio: 1.25,
              ),
              itemBuilder: (context, index) {
                if (index == visible.length) {
                  return InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: () => context.go('/goals'),
                    child: Container(
                      decoration: BoxDecoration(
                        color: c.card.withValues(alpha: 0.65),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: c.border),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        '+$hidden hedef daha',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                    ),
                  );
                }
                final goal = visible[index];
                final progress = progressById[goal.id];
                final isAcc = goal.isAccumulation;
                final tone = isAcc ? c.primary : c.accent;
                final amount = isAcc
                    ? (progress?.remainingAmount ?? goal.targetAmount ?? '0')
                    : (progress?.remainingLimit ?? goal.targetSpendingAmount);
                final pct = (progress?.clampedPercent ?? 0) / 100;

                return LedgerCard(
                  padding: const EdgeInsets.all(12),
                  backgroundColor: tone.withValues(alpha: isAcc ? 0.10 : 0.16),
                  borderColor: tone.withValues(alpha: 0.45),
                  onTap: () => context.go('/goals?hedef=${goal.id}'),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: c.card.withValues(alpha: 0.85),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          isAcc ? 'Birikim' : 'Tasarruf',
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(fontSize: 10, letterSpacing: 0.3),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        goal.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      Text(
                        isAcc ? 'Kalan tutar' : goal.categoryName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall
                            ?.copyWith(fontSize: 11),
                      ),
                      const Spacer(),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: LinearProgressIndicator(
                          value: pct,
                          minHeight: 5,
                          backgroundColor: c.background.withValues(alpha: 0.75),
                          valueColor: AlwaysStoppedAnimation<Color>(
                            isAcc ? c.primary : c.accentForeground,
                          ),
                        ),
                      ),
                      const SizedBox(height: 5),
                      MoneyText(
                        formatKurus(amountToKurus(amount)),
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w900,
                          color: isAcc ? c.primary : c.foreground,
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

class _SummaryStatusCard extends StatelessWidget {
  const _SummaryStatusCard({required this.summary});
  final TransactionSummary? summary;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final currInc = amountToKurus(summary?.income ?? '0');
    final currExp = amountToKurus(summary?.expense ?? '0');
    final prevInc = amountToKurus(summary?.previousIncome ?? '0');
    final prevExp = amountToKurus(summary?.previousExpense ?? '0');
    final maxVal = math.max(
      math.max(currInc, currExp),
      math.max(prevInc, math.max(prevExp, 1)),
    );

    return LedgerCard(
      padding: const EdgeInsets.all(18),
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
                      'AYLIK DURUM PENCERESİ',
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Gelir ve gider akışı',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                  ],
                ),
              ),
              const StampLabel(text: 'Canlı özet', rotate: false),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: <Widget>[
              Expanded(
                child: _TrendMiniCard(
                  label: 'Gider eğilimi',
                  amount: formatKurus(currExp),
                  changePercent: summary?.expenseChangePercent,
                  increaseLabel: 'gider arttı',
                  decreaseLabel: 'gider azaldı',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _TrendMiniCard(
                  label: 'Gelir eğilimi',
                  amount: formatKurus(currInc),
                  changePercent: summary?.incomeChangePercent,
                  increaseLabel: 'gelir arttı',
                  decreaseLabel: 'gelir azaldı',
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _FlowBarRow(
            label: 'Bu ay gelir',
            value: formatKurus(currInc),
            fraction: currInc / maxVal,
            color: c.primary,
          ),
          const SizedBox(height: 8),
          _FlowBarRow(
            label: 'Bu ay gider',
            value: formatKurus(currExp),
            fraction: currExp / maxVal,
            color: c.accent,
          ),
          const SizedBox(height: 8),
          _FlowBarRow(
            label: 'Geçen ay gelir',
            value: formatKurus(prevInc),
            fraction: prevInc / maxVal,
            color: c.primary.withValues(alpha: 0.45),
          ),
          const SizedBox(height: 8),
          _FlowBarRow(
            label: 'Geçen ay gider',
            value: formatKurus(prevExp),
            fraction: prevExp / maxVal,
            color: c.accent.withValues(alpha: 0.45),
          ),
        ],
      ),
    );
  }
}

class _TrendMiniCard extends StatelessWidget {
  const _TrendMiniCard({
    required this.label,
    required this.amount,
    required this.changePercent,
    required this.increaseLabel,
    required this.decreaseLabel,
  });

  final String label;
  final String amount;
  final String? changePercent;
  final String increaseLabel;
  final String decreaseLabel;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final parsed = changePercent != null
        ? double.tryParse(changePercent!.replaceAll(',', '.'))
        : null;

    String badgeText;
    IconData? icon;
    if (parsed == null) {
      badgeText = 'Geçen ay verisi yok';
    } else if (parsed == 0) {
      badgeText = 'Geçen ayla aynı';
    } else if (parsed > 0) {
      badgeText = '${formatPercentTR(changePercent)} · $increaseLabel';
      icon = LucideIcons.arrowUpRight;
    } else {
      badgeText = '${formatPercentTR(changePercent)} · $decreaseLabel';
      icon = LucideIcons.arrowDownRight;
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: c.muted.withValues(alpha: 0.42),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(label, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 4),
          MoneyText(
            amount,
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 5),
          Row(
            children: <Widget>[
              if (icon != null) ...<Widget>[
                Icon(icon, size: 13, color: c.mutedForeground),
                const SizedBox(width: 3),
              ],
              Expanded(
                child: Text(
                  badgeText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(fontSize: 11),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _FlowBarRow extends StatelessWidget {
  const _FlowBarRow({
    required this.label,
    required this.value,
    required this.fraction,
    required this.color,
  });

  final String label;
  final String value;
  final double fraction;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Text(label, style: Theme.of(context).textTheme.bodySmall),
            MoneyText(
              value,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(fontWeight: FontWeight.w700, color: c.foreground),
            ),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: fraction.clamp(0.0, 1.0),
            minHeight: 8,
            backgroundColor: c.muted,
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
      ],
    );
  }
}
