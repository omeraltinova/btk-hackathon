/// Dashboard overview — mobile adaptation of the web `dashboard-client.tsx`
/// `view="overview"` branch: KPI strip, insight banner, budget envelopes,
/// goal rail, month-end projection, income/expense flow, category pie,
/// household benchmarks, monthly summary share card, kid mode shelf and
/// the first-run onboarding tour.
library;

import 'dart:async';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../app_theme.dart';
import '../../core/share_origin.dart';
import '../../core/format.dart';
import '../../data/api_client.dart';
import '../../data/local_state.dart';
import '../../data/models.dart';
import '../../data/services.dart';
import '../../data/session.dart';
import '../../shared/widgets.dart';

/// localStorage parity with the web's OnboardingTour key.
const String _tourStorageKey = 'cuzdan-kocu.onboarding-tour';

/// Envelope preview count before the "show all" shortcut (web parity).
const int _envelopePreviewLimit = 4;

/// Goal rail tile cap (web parity).
const int _goalRailLimit = 6;

/// Illustrative "average Turkish household" benchmarks in TL/month, keyed by
/// tr-lowercased category names (both spellings for dotted letters).
const Map<String, int> _householdBenchmarks = {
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

class DashboardPage extends ConsumerStatefulWidget {
  const DashboardPage({super.key});

  @override
  ConsumerState<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends ConsumerState<DashboardPage> {
  // --------------------------------------------------------------------
  // Loaded data (web parity: same endpoints, same shapes).
  // --------------------------------------------------------------------
  List<Transaction> _transactions = const [];
  TransactionSummary? _summary;
  List<Subscription> _subscriptions = const [];
  List<SavingGoal> _goals = const [];
  Map<String, SavingGoalProgress> _progressByGoalId = const {};
  List<ProactiveInsight> _insights = const [];
  // Kid badges need completed goals too, so kids additionally load all goals
  // (web's KidBadgesShelf fetches /api/saving-goals without a status filter).
  List<SavingGoal> _kidAllGoals = const [];

  bool _isLoading = true;
  bool _isRefreshingInsights = false;
  String? _error;
  String? _dataUserId;
  int _loadGeneration = 0;
  NavigatorState? _summaryNavigator;
  ModalRoute<dynamic>? _summaryRoute;

  /// Pending optimistic insight dismissals: insight id → 5s flush timer.
  final Map<String, Timer> _pendingDismissals = {};

  /// Guards the once-per-install onboarding tour.
  bool _tourHandled = false;

  /// Selected donut slice index (null when nothing is tapped).
  int? _selectedPieIndex;

  @override
  void initState() {
    super.initState();
    // Reload everything when the effective user changes (profile switch).
    ref.listenManual(
      sessionProvider.select(
        (s) => (s.user?.id ?? '', s.activeProfileUser?.id ?? ''),
      ),
      (previous, next) {
        if (previous != next) {
          _closeSummarySheet();
          for (final timer in _pendingDismissals.values) {
            timer.cancel();
          }
          _pendingDismissals.clear();
          Future.microtask(_load);
        }
      },
    );
    Future.microtask(_load);
  }

  @override
  void dispose() {
    _closeSummarySheet();
    for (final timer in _pendingDismissals.values) {
      timer.cancel();
    }
    _pendingDismissals.clear();
    super.dispose();
  }

  // --------------------------------------------------------------------
  // Data loading
  // --------------------------------------------------------------------

  bool _isCurrentLoad(int generation, String userId) =>
      mounted &&
      generation == _loadGeneration &&
      ref.read(sessionProvider).isLoggedIn &&
      ref.read(sessionProvider).effectiveUser.id == userId;

  Future<void> _load() async {
    if (!mounted) return;
    final session = ref.read(sessionProvider);
    if (!session.isLoggedIn) return;
    final userId = session.effectiveUser.id;
    final generation = ++_loadGeneration;
    final isKid = session.isKid;

    setState(() {
      if (_dataUserId != userId) {
        _transactions = const [];
        _summary = null;
        _subscriptions = const [];
        _goals = const [];
        _progressByGoalId = const {};
        _insights = const [];
        _kidAllGoals = const [];
        _isRefreshingInsights = false;
      }
      _dataUserId = userId;
      _isLoading = true;
      _error = null;
    });

    try {
      // Materialize due recurring records first (fire-and-forget, non-fatal).
      unawaited(ref.read(recurringServiceProvider).materialize());

      final txService = ref.read(transactionServiceProvider);
      final subService = ref.read(subscriptionServiceProvider);
      final goalService = ref.read(savingGoalServiceProvider);
      final insightService = ref.read(insightServiceProvider);

      final results = await Future.wait<dynamic>([
        txService.list(),
        txService.summary(),
        subService.list(),
        goalService.list(status: 'active'),
        insightService.list(),
      ]);

      if (!_isCurrentLoad(generation, userId)) return;
      final transactions = results[0] as List<Transaction>;
      final summary = results[1] as TransactionSummary;
      final subscriptions = results[2] as List<Subscription>;
      final goals = results[3] as List<SavingGoal>;
      final insights = results[4] as List<ProactiveInsight>;

      // Per-goal progress rows (web parity: failures bubble up to the banner).
      final progressRows = await Future.wait(
        goals.map((goal) => goalService.progress(goal.id)),
      );

      if (!_isCurrentLoad(generation, userId)) return;
      // Kid badges want all goals (completed included) — silent fallback.
      var kidAllGoals = const <SavingGoal>[];
      if (isKid) {
        try {
          kidAllGoals = await goalService.list();
        } catch (_) {
          kidAllGoals = const [];
        }
      }

      if (!_isCurrentLoad(generation, userId)) return;
      setState(() {
        _transactions = transactions;
        _summary = summary;
        _subscriptions = subscriptions;
        _goals = goals;
        _progressByGoalId = {
          for (final progress in progressRows) progress.goal.id: progress,
        };
        _insights = insights;
        _kidAllGoals = kidAllGoals;
        _isLoading = false;
        _error = null;
        _selectedPieIndex = null;
      });

      await _maybeStartOnboardingTour();
    } catch (err) {
      if (!_isCurrentLoad(generation, userId)) return;
      setState(() {
        _isLoading = false;
        _error = _friendlyError(
          err,
          'Bütçe verileri yüklenemedi, biraz sonra tekrar dener misin?',
        );
      });
    }
  }

  String _friendlyError(Object err, String fallback) =>
      err is ApiException ? err.detail : fallback;

  // --------------------------------------------------------------------
  // Insight actions
  // --------------------------------------------------------------------

  String _insightRoute(ProactiveInsight insight) {
    switch (insight.insightType) {
      case 'upcoming_recurring':
      case 'receipt_activity':
        return '/transactions';
      default:
        return '/dashboard';
    }
  }

  Future<void> _refreshInsights() async {
    final generation = _loadGeneration;
    final userId = ref.read(sessionProvider).effectiveUser.id;
    setState(() {
      _isRefreshingInsights = true;
      _error = null;
    });
    try {
      final next = await ref.read(insightServiceProvider).refresh();
      if (!_isCurrentLoad(generation, userId)) return;
      setState(() => _insights = next);
    } catch (err) {
      if (!_isCurrentLoad(generation, userId)) return;
      setState(
        () => _error = _friendlyError(
          err,
          'Koç notları yenilenemedi, tekrar dener misin?',
        ),
      );
    } finally {
      if (_isCurrentLoad(generation, userId)) {
        setState(() => _isRefreshingInsights = false);
      }
    }
  }

  void _dismissInsight(ProactiveInsight target) {
    if (_pendingDismissals.containsKey(target.id)) return;
    final generation = _loadGeneration;
    final userId = ref.read(sessionProvider).effectiveUser.id;

    // Optimistic UI: drop the banner immediately.
    setState(() {
      _insights = _insights
          .where((insight) => insight.id != target.id)
          .toList();
      _error = null;
    });

    final timer = Timer(const Duration(seconds: 5), () {
      _pendingDismissals.remove(target.id);
      _flushInsightDismissal(target);
    });
    _pendingDismissals[target.id] = timer;

    showAppToast(
      context,
      'Koç notu kapatıldı.',
      actionLabel: 'Geri al',
      onAction: () {
        final pending = _pendingDismissals.remove(target.id);
        if (pending == null || !_isCurrentLoad(generation, userId)) return;
        pending.cancel();
        setState(() {
          if (!_insights.any((insight) => insight.id == target.id)) {
            _insights = [target, ..._insights];
          }
        });
      },
    );
  }

  Future<void> _flushInsightDismissal(ProactiveInsight target) async {
    final generation = _loadGeneration;
    final userId = ref.read(sessionProvider).effectiveUser.id;
    try {
      await ref.read(insightServiceProvider).dismiss(target.id);
    } catch (err) {
      if (!_isCurrentLoad(generation, userId)) return;
      setState(() {
        if (!_insights.any((insight) => insight.id == target.id)) {
          _insights = [target, ..._insights];
        }
        _error = _friendlyError(
          err,
          'Koç notu kapatılamadı, tekrar dener misin?',
        );
      });
    }
  }

  void _startSmartPlan() {
    ref
        .read(pendingChatMessageProvider.notifier)
        .setPendingChatMessage(
          message:
              'Akıllı hedef planı çıkar. Son harcamalarıma bakıp nereden kısabileceğimi ve hangi birikim hedefini açabileceğimi öner.',
          source: 'dashboard',
          title: 'Akıllı hedef planı',
          startNew: true,
        );
    ref.read(activeConversationIdProvider.notifier).clear();
    context.push('/chat');
  }

  // --------------------------------------------------------------------
  // Onboarding tour
  // --------------------------------------------------------------------

  Future<void> _maybeStartOnboardingTour() async {
    if (_tourHandled) return;
    final session = ref.read(sessionProvider);
    if (!session.isLoggedIn || session.isKid) return;
    final userId = session.effectiveUser.id;
    final generation = _loadGeneration;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getString(_tourStorageKey) != null) {
        _tourHandled = true;
        return;
      }
    } catch (_) {
      return; // storage unavailable — skip the tour, never block the UI
    }
    if (!_isCurrentLoad(generation, userId)) return;
    _tourHandled = true;

    // Small delay so the dashboard layout settles behind the overlay.
    await Future<void>.delayed(const Duration(milliseconds: 600));
    if (!mounted || !_isCurrentLoad(generation, userId)) return;
    if (ref.read(sessionProvider).isKid) return;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return _OnboardingTourDialog(
          onFinish: (reason, route) async {
            Navigator.of(dialogContext).pop();
            try {
              final prefs = await SharedPreferences.getInstance();
              await prefs.setString(_tourStorageKey, reason);
            } catch (_) {
              // best-effort persistence
            }
            if (route != null && mounted) context.go(route);
          },
        );
      },
    );
  }

  // --------------------------------------------------------------------
  // Build
  // --------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    final isKid = session.isLoggedIn ? session.isKid : false;
    if (session.isLoggedIn && _dataUserId != session.effectiveUser.id) {
      return const SafeArea(child: Center(child: CircularProgressIndicator()));
    }
    final learnProgress = ref.watch(learnProgressProvider);

    // Monthly fallbacks straight from transactions (used while the summary
    // is missing), web parity.
    final now = istanbulNow();
    var fallbackIncome = 0;
    var fallbackExpense = 0;
    var fallbackBalance = 0;
    for (final tx in _transactions) {
      if (!_isCurrentMonth(tx.occurredAt, now)) continue;
      final signed = transactionAmountToKurus(tx.amount, tx.type);
      fallbackBalance += signed;
      if (tx.type == 'income') {
        fallbackIncome += signed;
      } else {
        fallbackExpense += -signed;
      }
    }
    final monthlyIncome = _summary != null
        ? amountToKurus(_summary!.income)
        : fallbackIncome;
    final monthlyExpense = _summary != null
        ? amountToKurus(_summary!.expense)
        : fallbackExpense;
    final balance = _summary != null
        ? amountToKurus(_summary!.balance)
        : fallbackBalance;

    var recurringIncomeTotal = 0;
    var recurringExpenseTotal = 0;
    for (final subscription in _subscriptions) {
      if (!subscription.isActive) continue;
      final monthly = amountToKurus(subscription.monthlyEquivalent);
      if (subscription.type == 'income') {
        recurringIncomeTotal += monthly;
      } else {
        recurringExpenseTotal += monthly;
      }
    }
    final recurringNetTotal = recurringIncomeTotal - recurringExpenseTotal;

    ProactiveInsight? primaryInsight;
    for (final insight in _insights) {
      if (insight.isDismissed) continue;
      primaryInsight = insight;
      break;
    }

    final benchmarkRows = _summary != null
        ? _benchmarkRows(_summary!.categoryTotals)
        : const <_BenchmarkRow>[];

    final children = <Widget>[
      if (_isLoading)
        const Padding(
          padding: EdgeInsets.only(bottom: 8),
          child: LinearProgressIndicator(minHeight: 2),
        ),
      if (_error != null) ErrorBanner(message: _error!, onRetry: _load),

      // 1. Kid hero + badges + coach suggestion.
      if (isKid) ...[
        _kidSummaryCard(monthlyIncome, monthlyExpense),
        _kidBadgesCard(
          income: monthlyIncome,
          expense: monthlyExpense,
          learnStarted: learnProgress.isNotEmpty,
        ),
        _kidSuggestionCard(),
      ],

      // 2. Empty state hero (after the first successful load).
      if (!_isLoading && _transactions.isEmpty && _subscriptions.isEmpty)
        _emptyHeroCard(isKid),

      // 3. KPI strip.
      if (isKid)
        _kpiSection([
          StatTile(
            label: 'Bu ay biriktirdiğin',
            value: formatKurus(monthlyIncome),
            sub: 'Harçlık ve hediye toplamı',
            valueColor: Theme.of(context).colorScheme.primary,
          ),
          StatTile(
            label: 'Bu ay harcadığın',
            value: formatKurus(monthlyExpense),
            sub: 'Alışveriş ve eğlence',
          ),
          StatTile(
            label: 'Cüzdanda kalan',
            value: formatKurus(balance),
            sub: 'Biriktirebileceğin tutar',
          ),
        ])
      else
        _kpiSection([
          StatTile(
            label: 'Bu ay bütçelenen',
            value: formatAmount(_summary?.budgetedMonth),
            sub: 'Zarf limitlerinin toplamı',
          ),
          StatTile(
            label: 'Bu ay harcanan',
            value: formatAmount(_summary?.spentMonth),
            sub: 'Toplam aylık gider',
          ),
          StatTile(
            label: 'Kalan bütçe',
            value: formatAmount(_summary?.remainingBudget),
            sub: 'Ay sonuna kadar kullanılabilir',
          ),
          StatTile(
            label: 'Tekrarlayan net',
            value: formatKurus(recurringNetTotal),
            sub:
                'Gelir ${formatKurus(recurringIncomeTotal)} / gider ${formatKurus(recurringExpenseTotal)}',
          ),
          StatTile(
            label: 'Riskli kategori',
            value: _summary?.riskyCategory?.label ?? 'Riskli zarf yok',
            sub: _summary?.riskyCategory != null
                ? '${formatAmount(_summary!.riskyCategory!.spent)} / ${formatAmount(_summary!.riskyCategory!.budget)}'
                : 'Bütçe aşımı görünmüyor',
          ),
        ]),

      // 4. Insight banner (kid and adult).
      _insightBannerCard(primaryInsight),

      // 5-11. Adult-only sections.
      if (!isKid) ...[
        _envelopeBoardCard(),
        _goalRailCard(),
        _projectionCard(),
        _flowCard(),
        _pieCard(),
        if (_summary != null && benchmarkRows.isNotEmpty)
          _benchmarksCard(benchmarkRows),
        if (_summary != null) _monthlySummaryButton(_summary!),
      ],
    ];

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const SizedBox(height: 16),
            children[i],
          ],
        ],
      ),
    );
  }

  // --------------------------------------------------------------------
  // Section: kid hero
  // --------------------------------------------------------------------

  Widget _kidSummaryCard(int income, int expense) {
    final scheme = Theme.of(context).colorScheme;
    return LedgerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const StampChip('Kumbaranın özeti'),
          const SizedBox(height: 10),
          Text(
            'Merhaba! Cüzdanın bugün nasıl görünüyor?',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: StatTile(
                  label: 'Bu ay kumbarana giren',
                  value: formatKurus(income),
                  valueColor: scheme.primary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: StatTile(
                  label: 'Bu ay kumbarandan çıkan',
                  value: formatKurus(expense),
                  valueColor: scheme.tertiary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Yeni bir harçlık ya da gider eklemek için aşağıdaki Hareketler kartını kullanabilirsin.',
            style: TextStyle(
              fontSize: 12.5,
              height: 1.5,
              color: scheme.onSurface.withValues(alpha: 0.6),
            ),
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------------------------
  // Section: kid badges shelf
  // --------------------------------------------------------------------

  Widget _kidBadgesCard({
    required int income,
    required int expense,
    required bool learnStarted,
  }) {
    final scheme = Theme.of(context).colorScheme;

    int goalProgressPercent(SavingGoal goal) {
      final target = goal.goalType == 'accumulation'
          ? amountToKurus(goal.targetAmount)
          : amountToKurus(goal.targetSpendingAmount);
      if (target <= 0) return 0;
      final current = amountToKurus(goal.currentAmount);
      if (current <= 0) return 0;
      final percent = (current / target) * 100;
      return percent.clamp(0, 100).round();
    }

    final hasReceipt = _transactions.any((tx) => tx.source == 'receipt_ocr');
    final accumulationGoals = _kidAllGoals.where(
      (goal) => goal.goalType == 'accumulation',
    );
    final hasAccumulationProgress = accumulationGoals.any(
      (goal) => amountToKurus(goal.currentAmount) > 0,
    );
    final hasGoalAt50 = _kidAllGoals.any(
      (goal) => goal.status == 'completed' || goalProgressPercent(goal) >= 50,
    );

    final badges = <_KidBadge>[
      _KidBadge(
        title: 'İlk hareket',
        detail: 'İlk işlemini kaydettin.',
        icon: Icons.auto_awesome_rounded,
        earned: _transactions.isNotEmpty,
      ),
      _KidBadge(
        title: 'Fiş kahramanı',
        detail: 'Bir fişi taradın.',
        icon: Icons.receipt_long_rounded,
        earned: hasReceipt,
      ),
      _KidBadge(
        title: 'Bütçe denetçisi',
        detail: 'Bu ay kumbaran artıda.',
        icon: Icons.account_balance_wallet_rounded,
        earned: income - expense > 0,
      ),
      _KidBadge(
        title: 'Hedef bekçisi',
        detail: 'Bir hedefi yarıyı geçirdin.',
        icon: Icons.flag_rounded,
        earned: hasGoalAt50,
      ),
      _KidBadge(
        title: 'Kumbara dolduran',
        detail: 'Birikim hedefine katkı yaptın.',
        icon: Icons.savings_rounded,
        earned: hasAccumulationProgress,
      ),
      _KidBadge(
        title: 'Ders meraklısı',
        detail: 'İlk dersi açtın.',
        icon: Icons.menu_book_rounded,
        earned: learnStarted,
      ),
    ];
    final earnedCount = badges.where((badge) => badge.earned).length;

    return LedgerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(child: Eyebrow('Kazandığın rozetler')),
              Text(
                '$earnedCount/${badges.length}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: scheme.onSurface,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              const gap = 8.0;
              final cellWidth = (constraints.maxWidth - gap * 2) / 3;
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (final badge in badges) _kidBadgeCell(badge, cellWidth),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _kidBadgeCell(_KidBadge badge, double width) {
    final scheme = Theme.of(context).colorScheme;
    final color = scheme.primary;
    return Container(
      width: width,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: badge.earned ? color.withValues(alpha: 0.45) : scheme.outline,
        ),
        color: badge.earned
            ? color.withValues(alpha: 0.08)
            : scheme.onSurface.withValues(alpha: 0.04),
      ),
      child: Opacity(
        opacity: badge.earned ? 1 : 0.7,
        child: Column(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: badge.earned
                    ? color
                    : scheme.onSurface.withValues(alpha: 0.08),
              ),
              child: Icon(
                badge.earned ? badge.icon : Icons.lock_outline_rounded,
                size: 16,
                color: badge.earned
                    ? scheme.onPrimary
                    : scheme.onSurface.withValues(alpha: 0.55),
              ),
            ),
            const SizedBox(height: 7),
            Text(
              badge.title,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 3),
            Text(
              badge.detail,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 9.5,
                height: 1.25,
                color: scheme.onSurface.withValues(alpha: 0.55),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // --------------------------------------------------------------------
  // Section: kid coach suggestion
  // --------------------------------------------------------------------

  Widget _kidSuggestionCard() {
    final scheme = Theme.of(context).colorScheme;
    return LedgerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const StampChip('Koçun mini önerisi'),
          const SizedBox(height: 10),
          const Text(
            'Para biriktirmek aslında oyun gibi.',
            style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          Text(
            'Bir sonraki harçlığında kumbaranın için küçük bir hedef seçmek ister misin? Koç sekmesinden sorabilirsin.',
            style: TextStyle(
              fontSize: 12.5,
              height: 1.5,
              color: scheme.onSurface.withValues(alpha: 0.6),
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: () => context.push('/chat'),
            icon: const Icon(Icons.chat_bubble_outline_rounded, size: 16),
            label: const Text('Koçla sohbet et'),
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------------------------
  // Section: empty hero
  // --------------------------------------------------------------------

  Widget _emptyHeroCard(bool isKid) {
    if (isKid) {
      return LedgerCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const StampChip('Hoş geldin'),
            const SizedBox(height: 10),
            const Text(
              'Kumbara burada başlıyor!',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            Text(
              'İlk harçlığını veya bir alışverişini ekle, kumbaran hemen şekillenmeye başlar.',
              style: TextStyle(
                fontSize: 12.5,
                height: 1.5,
                color: Theme.of(
                  context,
                ).colorScheme.onSurface.withValues(alpha: 0.6),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: [
                FilledButton.icon(
                  onPressed: () => context.push('/transactions'),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Hareket ekle'),
                ),
                OutlinedButton.icon(
                  onPressed: () => context.push('/chat'),
                  icon: const Icon(Icons.chat_bubble_outline_rounded, size: 16),
                  label: const Text('Koça sor'),
                ),
              ],
            ),
          ],
        ),
      );
    }

    return LedgerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const StampChip('Yeni başlangıç'),
          const SizedBox(height: 10),
          const Text(
            'Cüzdan Koçu seni dinlemeye hazır. Hadi ilk veriyi girelim.',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              height: 1.25,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Bir işlem, bir fiş ya da sohbette tek soru — koç o veriden başlayarak senin için harcamayı kategorize eder ve proaktif notlar üretir.',
            style: TextStyle(
              fontSize: 12.5,
              height: 1.5,
              color: Theme.of(
                context,
              ).colorScheme.onSurface.withValues(alpha: 0.6),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: [
              FilledButton.icon(
                onPressed: () => context.push('/transactions'),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('İşlem ekle'),
              ),
              OutlinedButton.icon(
                onPressed: () => context.push('/chat'),
                icon: const Icon(Icons.chat_bubble_outline_rounded, size: 16),
                label: const Text('Sohbette sor'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------------------------
  // Section: KPI strip (2 per row, odd last tile spans full width)
  // --------------------------------------------------------------------

  Widget _kpiSection(List<Widget> tiles) {
    final rows = <Widget>[];
    for (var i = 0; i < tiles.length; i += 2) {
      if (i + 1 < tiles.length) {
        rows.add(
          Row(
            children: [
              Expanded(child: tiles[i]),
              const SizedBox(width: 12),
              Expanded(child: tiles[i + 1]),
            ],
          ),
        );
      } else {
        rows.add(tiles[i]);
      }
    }
    return Column(
      children: [
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0) const SizedBox(height: 12),
          rows[i],
        ],
      ],
    );
  }

  // --------------------------------------------------------------------
  // Section: insight banner
  // --------------------------------------------------------------------

  Widget _insightBannerCard(ProactiveInsight? insight) {
    final scheme = Theme.of(context).colorScheme;
    final severity = insight?.severity ?? 'info';
    final color = severityColor(context, severity);
    final title =
        insight?.title ??
        (_isLoading ? 'Koç notu hazırlanıyor' : 'Şu an yeni uyarı yok');
    final visibleCount = _insights.where((item) => !item.isDismissed).length;

    Widget body;
    if (_isLoading) {
      body = Row(
        children: [
          const SizedBox(
            width: 14,
            height: 14,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          const SizedBox(width: 8),
          const Expanded(child: Text('Güncel hareketler okunuyor.')),
        ],
      );
    } else if (insight != null) {
      final isOverspend =
          insight.insightType == 'spending_spike' ||
          insight.insightType == 'category_overspending';
      final wantsPlan =
          insight.insightType == 'monthly_status' ||
          insight.insightType == 'savings_opportunity';

      final actions = <Widget>[
        if (insight.actionLabel != null)
          FilledButton.icon(
            onPressed: () => context.push(_insightRoute(insight)),
            icon: const Icon(Icons.arrow_forward_rounded, size: 15),
            label: Text(insight.actionLabel!),
            style: FilledButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            ),
          ),
        if (isOverspend && insight.actionLabel == null)
          FilledButton.icon(
            onPressed: () => context.push('/goals'),
            icon: const Icon(Icons.track_changes_rounded, size: 15),
            label: const Text('Tasarruf hedefi aç'),
            style: FilledButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            ),
          ),
        if (wantsPlan)
          FilledButton.tonal(
            onPressed: _startSmartPlan,
            style: FilledButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            ),
            child: const Row(
              children: [
                Icon(Icons.auto_awesome_rounded, size: 15),
                SizedBox(width: 6),
                Text('Plan çıkar'),
              ],
            ),
          ),
        IconButton(
          tooltip: 'Koç notlarını yenile',
          onPressed: _isRefreshingInsights ? null : _refreshInsights,
          icon: _isRefreshingInsights
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.refresh_rounded, size: 19),
        ),
        IconButton(
          tooltip: 'Bu uyarıyı kapat',
          onPressed: () => _dismissInsight(insight),
          icon: const Icon(Icons.highlight_off_outlined, size: 19),
        ),
      ];

      body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            insight.content,
            style: const TextStyle(fontSize: 13, height: 1.5),
          ),
          if (visibleCount > 1) ...[
            const SizedBox(height: 8),
            Text(
              '+${visibleCount - 1} ek koç notu hazır.',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
          ],
          const SizedBox(height: 10),
          Wrap(spacing: 6, runSpacing: 6, children: actions),
        ],
      );
    } else {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Yeni işlem, fiş veya tekrarlayan kayıt geldikçe koç buraya uyarı çıkarır.',
            style: TextStyle(fontSize: 13, height: 1.5),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _isRefreshingInsights ? null : _refreshInsights,
            icon: _isRefreshingInsights
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh_rounded, size: 15),
            label: const Text('Yeniden tara'),
            style: OutlinedButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            ),
          ),
        ],
      );
    }

    return LedgerCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: scheme.tertiary,
            ),
            child: Icon(
              Icons.credit_card_rounded,
              size: 20,
              color: scheme.onSurface,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                StampChip(severityLabel(severity), color: color),
                const SizedBox(height: 8),
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 8),
                body,
              ],
            ),
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------------------------
  // Section: budget envelopes ("Zarf özeti")
  // --------------------------------------------------------------------

  Widget _envelopeBoardCard() {
    final scheme = Theme.of(context).colorScheme;

    final envelopes = (_summary?.envelopes ?? const [])
        .where((envelope) => amountToKurus(envelope.budget) > 0)
        .toList();
    // Stable order (web parity): over → watch → savings → safe, ties keep
    // the backend order (Dart's sort is not stable, so index breaks ties).
    final indexed =
        [for (var i = 0; i < envelopes.length; i++) (i, envelopes[i])]
          ..sort((first, second) {
            int priority(TransactionBudgetEnvelope envelope) {
              if (envelope.status == 'over') return 0;
              if (envelope.status == 'watch') return 1;
              if (envelope.isSavingsGoal) return 2;
              return 3;
            }

            final byPriority = priority(first.$2) - priority(second.$2);
            return byPriority != 0 ? byPriority : first.$1 - second.$1;
          });
    final ordered = [for (final entry in indexed) entry.$2];
    final preview = ordered.take(_envelopePreviewLimit).toList();
    final hiddenCount = ordered.length - preview.length;

    Widget row(TransactionBudgetEnvelope envelope) {
      final budget = amountToKurus(envelope.budget);
      final spent = amountToKurus(envelope.spent);
      final remaining = amountToKurus(envelope.remaining);
      final safeDaily = amountToKurus(envelope.safeDailyAmount);
      final percent = budget > 0 ? spent / budget : 0.0;

      final Color barColor;
      final String statusLabel;
      final Color badgeColor;
      if (envelope.isSavingsGoal) {
        barColor = scheme.primary;
        statusLabel = 'Birikim';
        badgeColor = scheme.primary;
      } else if (envelope.status == 'over') {
        barColor = scheme.error;
        statusLabel = 'Aşıldı';
        badgeColor = scheme.error;
      } else if (envelope.status == 'watch') {
        barColor = scheme.tertiary;
        statusLabel = 'Dikkat';
        badgeColor = scheme.tertiary;
      } else {
        barColor = scheme.onSurface.withValues(alpha: 0.45);
        statusLabel = 'Rahat';
        badgeColor = scheme.onSurface.withValues(alpha: 0.55);
      }

      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: scheme.outline.withValues(alpha: 0.7)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  envelope.label,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                StampChip(statusLabel, color: badgeColor),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              _formatUsedPercent(envelope.usedPercent),
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: scheme.onSurface.withValues(alpha: 0.55),
              ),
            ),
            const SizedBox(height: 8),
            UsageBar(percent: percent, color: barColor),
            const SizedBox(height: 8),
            Wrap(
              spacing: 10,
              runSpacing: 4,
              children: [
                Text(
                  'Bütçe ${formatKurus(budget)}',
                  style: _envelopeStatStyle(scheme),
                ),
                Text(
                  'Harcanan ${formatKurus(spent)}',
                  style: _envelopeStatStyle(scheme),
                ),
                Text(
                  '${envelope.isSavingsGoal ? 'Günlük hedef' : 'Güvenli günlük'} ${formatKurus(safeDaily)}',
                  style: _envelopeStatStyle(scheme),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Kalan ${formatKurus(remaining)}',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: remaining < 0 ? scheme.error : scheme.onSurface,
              ),
            ),
          ],
        ),
      );
    }

    return LedgerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Eyebrow('Zarf özeti'),
          const SizedBox(height: 6),
          const Text(
            'Aylık sınırlar kısa görünümde',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 12),
          if (preview.isEmpty)
            Text(
              'Zarf verisi oluşunca burada kısa bir liste görünür.',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: scheme.onSurface.withValues(alpha: 0.55),
              ),
            )
          else ...[
            for (var i = 0; i < preview.length; i++) ...[
              if (i > 0) const SizedBox(height: 10),
              row(preview[i]),
            ],
          ],
          if (ordered.isNotEmpty) ...[
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: () => context.push('/envelopes'),
                style: OutlinedButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                ),
                child: Text(
                  hiddenCount > 0
                      ? 'Tüm zarfları göster (+$hiddenCount)'
                      : 'Tüm zarfları göster',
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  TextStyle _envelopeStatStyle(ColorScheme scheme) => TextStyle(
    fontSize: 11.5,
    fontWeight: FontWeight.w700,
    color: scheme.onSurface.withValues(alpha: 0.55),
  );

  // --------------------------------------------------------------------
  // Section: goal rail ("Hedef rayı")
  // --------------------------------------------------------------------

  Widget _goalRailCard() {
    final scheme = Theme.of(context).colorScheme;
    final activeGoals = _goals
        .where((goal) => goal.status == 'active')
        .toList();
    final visible = activeGoals.take(_goalRailLimit).toList();
    final extraCount = activeGoals.length - visible.length;

    return LedgerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Eyebrow('Hedef rayı'),
                    SizedBox(height: 6),
                    Text(
                      'Birikim ve tasarruf',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: () => context.push('/goals'),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('Hedefleri aç'),
                    SizedBox(width: 4),
                    Icon(Icons.arrow_forward_rounded, size: 15),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_isLoading)
            Row(
              children: [
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                const SizedBox(width: 8),
                Text(
                  'Hedefler yükleniyor.',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: scheme.onSurface.withValues(alpha: 0.55),
                  ),
                ),
              ],
            )
          else if (visible.isEmpty)
            Text(
              'Aktif hedef yok. Birikim veya tasarruf hedefi eklediğinde burada kayan liste görünür.',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                height: 1.5,
                color: scheme.onSurface.withValues(alpha: 0.55),
              ),
            )
          else
            SizedBox(
              height: 150,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: extraCount > 0 ? visible.length + 1 : visible.length,
                separatorBuilder: (context, index) => const SizedBox(width: 10),
                itemBuilder: (context, index) {
                  if (index >= visible.length) {
                    return OutlinedButton(
                      onPressed: () => context.push('/goals'),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(110, double.infinity),
                      ),
                      child: Text('+$extraCount hedef daha'),
                    );
                  }
                  return _goalTile(visible[index]);
                },
              ),
            ),
        ],
      ),
    );
  }

  Widget _goalTile(SavingGoal goal) {
    final scheme = Theme.of(context).colorScheme;
    final progress = _progressByGoalId[goal.id];
    final isAccumulation = goal.goalType == 'accumulation';
    final badgeColor = isAccumulation ? scheme.primary : scheme.tertiary;

    final remaining = isAccumulation
        ? (progress?.remainingAmount ?? goal.targetAmount ?? '0')
        : (progress?.remainingLimit ?? goal.targetSpendingAmount);
    final progressValue = progress == null
        ? 0.0
        : (double.tryParse(progress.progressPercent.replaceAll(',', '.')) ?? 0)
                  .clamp(0, 100) /
              100;

    return GestureDetector(
      onTap: () => context.push('/goals?hedef=${Uri.encodeComponent(goal.id)}'),
      child: Container(
        width: 160,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: badgeColor.withValues(alpha: 0.35)),
          color: badgeColor.withValues(alpha: 0.06),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            StampChip(
              isAccumulation ? 'Birikim' : 'Tasarruf',
              color: badgeColor,
            ),
            const SizedBox(height: 8),
            Text(
              goal.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              isAccumulation ? 'Kalan tutar' : goal.categoryName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: scheme.onSurface.withValues(alpha: 0.55),
              ),
            ),
            const Spacer(),
            UsageBar(percent: progressValue, color: badgeColor),
            const SizedBox(height: 8),
            Text(
              formatKurus(amountToKurus(remaining)),
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
            ),
          ],
        ),
      ),
    );
  }

  // --------------------------------------------------------------------
  // Section: month-end projection
  // --------------------------------------------------------------------

  Widget _projectionCard() {
    final scheme = Theme.of(context).colorScheme;
    final today = istanbulNow();
    final elapsedDays = today.day >= 1 ? today.day : 1;
    final daysInMonth = DateTime(today.year, today.month + 1, 0).day;
    final daysLeft = daysInMonth - elapsedDays > 0
        ? daysInMonth - elapsedDays
        : 0;

    final currentExpense = amountToKurus(_summary?.expense);
    final remainingBudget = amountToKurus(_summary?.remainingBudget);
    final budgetedMonth = amountToKurus(_summary?.budgetedMonth);

    final projectedExpense = (currentExpense * daysInMonth / elapsedDays)
        .round();
    final safeDailyRaw = daysLeft > 0
        ? (remainingBudget / daysLeft).round()
        : 0;
    final safeDaily = safeDailyRaw < 0 ? 0 : safeDailyRaw;

    final scale =
        <double>[
          projectedExpense.toDouble(),
          budgetedMonth.toDouble(),
          currentExpense.toDouble(),
          1,
        ].reduce((a, b) => a > b ? a : b) *
        1.05;
    final actualPercent = (currentExpense / scale * 100).clamp(0.0, 100.0);
    final projectedPercent = (projectedExpense / scale * 100).clamp(0.0, 100.0);
    final projectionExtra = projectedPercent - actualPercent > 0
        ? projectedPercent - actualPercent
        : 0.0;
    final budgetPercent = budgetedMonth > 0
        ? (budgetedMonth / scale * 100).clamp(0.0, 100.0)
        : null;
    final exceedsBudget = budgetedMonth > 0 && projectedExpense > budgetedMonth;

    return LedgerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Eyebrow('Ay sonu projeksiyonu'),
          const SizedBox(height: 6),
          const Text(
            'Bu ay sonu ne olur?',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          Text(
            'Bu kart kesin taahhüt değil; sadece bugüne kadarki harcama temposunu aya yayarak görünür kılar.',
            style: TextStyle(
              fontSize: 12.5,
              height: 1.5,
              color: scheme.onSurface.withValues(alpha: 0.6),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: StatTile(
                  label: 'Mevcut hızla',
                  value: formatKurus(projectedExpense),
                  sub: 'ay sonu gider tahmini',
                  valueColor: scheme.primary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: StatTile(
                  label: 'Güvenli günlük tempo',
                  value: formatKurus(safeDaily),
                  sub: daysLeft > 0
                      ? '$daysLeft gün için yaklaşık üst sınır'
                      : 'Ay bugün kapanıyor',
                  valueColor: scheme.tertiary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: scheme.outline.withValues(alpha: 0.7)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'BUGÜNE KADAR / PROJEKSİYON',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.2,
                          color: scheme.onSurface.withValues(alpha: 0.55),
                        ),
                      ),
                    ),
                    Text(
                      'Gün $elapsedDays / $daysInMonth',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: scheme.onSurface.withValues(alpha: 0.55),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Semantics(
                  label:
                      'Bugüne kadar ${formatKurus(currentExpense)}, projeksiyon ${formatKurus(projectedExpense)}.'
                      '${budgetedMonth > 0 ? ' Bütçe ${formatKurus(budgetedMonth)}.' : ''}',
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: SizedBox(
                      height: 20,
                      width: double.infinity,
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final width = constraints.maxWidth;
                          final actualWidth = width * actualPercent / 100;
                          final extraWidth = width * projectionExtra / 100;
                          final budgetLeft = budgetPercent == null
                              ? null
                              : width * budgetPercent / 100 - 1;
                          return Stack(
                            children: [
                              Positioned.fill(
                                child: Container(
                                  color: scheme.onSurface.withValues(
                                    alpha: 0.08,
                                  ),
                                ),
                              ),
                              Positioned(
                                left: 0,
                                width: actualWidth,
                                top: 0,
                                bottom: 0,
                                child: Container(color: scheme.primary),
                              ),
                              if (projectionExtra > 0)
                                Positioned(
                                  left: actualWidth,
                                  width: extraWidth,
                                  top: 0,
                                  bottom: 0,
                                  child: CustomPaint(
                                    painter: _StripePainter(scheme.primary),
                                    size: Size.infinite,
                                  ),
                                ),
                              if (budgetLeft != null)
                                Positioned(
                                  left: budgetLeft < 0 ? 0 : budgetLeft,
                                  width: 2,
                                  top: 0,
                                  bottom: 0,
                                  child: Tooltip(
                                    message:
                                        'Bütçe sınırı: ${formatKurus(budgetedMonth)}',
                                    child: Container(color: scheme.tertiary),
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 14,
                  runSpacing: 4,
                  children: [
                    _legendDot(
                      color: scheme.primary,
                      label: 'Bugüne kadar ${formatKurus(currentExpense)}',
                    ),
                    _legendStriped(
                      color: scheme.primary,
                      label: 'Projeksiyon ${formatKurus(projectedExpense)}',
                    ),
                    if (budgetPercent != null)
                      _legendTick(
                        color: scheme.tertiary,
                        label: 'Bütçe ${formatKurus(budgetedMonth)}',
                      ),
                  ],
                ),
                if (exceedsBudget)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      'Mevcut tempo aylık bütçeyi aşıyor.',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: scheme.error,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _legendDot({required Color color, required String label}) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(shape: BoxShape.circle, color: color),
        ),
        const SizedBox(width: 6),
        Flexible(child: Text(label, style: _legendTextStyle())),
      ],
    );
  }

  Widget _legendStriped({required Color color, required String label}) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(2),
          child: SizedBox(
            width: 13,
            height: 10,
            child: CustomPaint(painter: _StripePainter(color)),
          ),
        ),
        const SizedBox(width: 6),
        Flexible(child: Text(label, style: _legendTextStyle())),
      ],
    );
  }

  Widget _legendTick({required Color color, required String label}) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 2, height: 12, color: color),
        const SizedBox(width: 6),
        Flexible(child: Text(label, style: _legendTextStyle())),
      ],
    );
  }

  TextStyle _legendTextStyle() => TextStyle(
    fontSize: 11.5,
    color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
  );

  // --------------------------------------------------------------------
  // Section: income/expense flow ("Gelir ve gider akışı")
  // --------------------------------------------------------------------

  Widget _flowCard() {
    final scheme = Theme.of(context).colorScheme;
    final currentIncome = amountToKurus(_summary?.income);
    final currentExpense = amountToKurus(_summary?.expense);
    final previousIncome = amountToKurus(_summary?.previousIncome);
    final previousExpense = amountToKurus(_summary?.previousExpense);
    final maxAmount = <int>[
      currentIncome,
      currentExpense,
      previousIncome,
      previousExpense,
      1,
    ].reduce((a, b) => a > b ? a : b);

    final bars = <(String, int, Color)>[
      ('Bu ay gelir', currentIncome, scheme.primary),
      ('Bu ay gider', currentExpense, scheme.tertiary),
      (
        'Geçen ay gelir',
        previousIncome,
        scheme.primary.withValues(alpha: 0.45),
      ),
      (
        'Geçen ay gider',
        previousExpense,
        scheme.tertiary.withValues(alpha: 0.45),
      ),
    ];

    return LedgerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Eyebrow('Aylık durum penceresi'),
          const SizedBox(height: 6),
          const Text(
            'Gelir ve gider akışı',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _trendTile(
                  label: 'Gider eğilimi',
                  value: currentExpense,
                  percent: _summary?.expenseChangePercent,
                  increaseLabel: 'gider arttı',
                  decreaseLabel: 'gider azaldı',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _trendTile(
                  label: 'Gelir eğilimi',
                  value: currentIncome,
                  percent: _summary?.incomeChangePercent,
                  increaseLabel: 'gelir arttı',
                  decreaseLabel: 'gelir azaldı',
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          for (final (label, value, color) in bars) ...[
            Row(
              children: [
                SizedBox(
                  width: 98,
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: scheme.onSurface.withValues(alpha: 0.6),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: UsageBar(
                    percent: value / maxAmount,
                    color: color,
                    height: 10,
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 104,
                  child: Text(
                    formatKurus(value),
                    textAlign: TextAlign.right,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            if (label != bars.last.$1) const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }

  Widget _trendTile({
    required String label,
    required int value,
    required String? percent,
    required String increaseLabel,
    required String decreaseLabel,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final numeric = _percentValue(percent);

    Widget badge;
    if (numeric == null) {
      badge = _trendBadgeChild(Text('Geçen ay verisi yok'), null);
    } else if (numeric == 0) {
      badge = _trendBadgeChild(const Text('Geçen ayla aynı'), null);
    } else {
      final up = numeric > 0;
      badge = _trendBadgeChild(
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              up ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded,
              size: 12,
            ),
            const SizedBox(width: 3),
            Flexible(
              child: Text(
                '${formatPercentTr(percent)} · ${up ? increaseLabel : decreaseLabel}',
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        up ? scheme.primary : scheme.tertiary,
      );
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: scheme.outline.withValues(alpha: 0.7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: scheme.onSurface.withValues(alpha: 0.6),
            ),
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              formatKurus(value),
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
          ),
          const SizedBox(height: 8),
          badge,
        ],
      ),
    );
  }

  Widget _trendBadgeChild(Widget child, Color? color) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        color:
            color?.withValues(alpha: 0.1) ??
            scheme.onSurface.withValues(alpha: 0.07),
      ),
      child: DefaultTextStyle(
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: color ?? scheme.onSurface,
        ),
        child: child,
      ),
    );
  }

  // --------------------------------------------------------------------
  // Section: category pie ("Bu ayki gider pastası")
  // --------------------------------------------------------------------

  Widget _pieCard() {
    final scheme = Theme.of(context).colorScheme;
    final totals = (_summary?.categoryTotals ?? const [])
        .where((total) => amountToKurus(total.amount) > 0)
        .toList();
    final total = totals.fold<int>(
      0,
      (sum, item) => sum + amountToKurus(item.amount),
    );

    return LedgerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Eyebrow('Kategori dağılımı'),
                    SizedBox(height: 6),
                    Text(
                      'Bu ayki gider pastası',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.pie_chart_outline_rounded,
                color: scheme.primary,
                size: 22,
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (total == 0)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: scheme.primary.withValues(alpha: 0.3),
                ),
              ),
              child: Column(
                children: [
                  const Text(
                    'Pasta için gider bekleniyor',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Kategorili ilk giderini eklediğinde dağılım burada gerçek veriden çizilecek.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12.5,
                      height: 1.5,
                      color: scheme.onSurface.withValues(alpha: 0.55),
                    ),
                  ),
                ],
              ),
            )
          else ...[
            Center(
              child: SizedBox(
                height: 210,
                width: 210,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: PieChart(
                        PieChartData(
                          sectionsSpace: 2,
                          centerSpaceRadius: 38,
                          sections: [
                            for (var i = 0; i < totals.length; i++)
                              PieChartSectionData(
                                value: amountToKurus(
                                  totals[i].amount,
                                ).toDouble(),
                                color:
                                    AppPalette.chartPalette[i %
                                        AppPalette.chartPalette.length],
                                radius: 70,
                                showTitle: false,
                              ),
                          ],
                          pieTouchData: PieTouchData(
                            touchCallback: (event, response) {
                              if (event is FlTapUpEvent) {
                                final index = response?.touchedSection == null
                                    ? null
                                    : response!
                                          .touchedSection!
                                          .touchedSectionIndex;
                                setState(
                                  () => _selectedPieIndex = index == -1
                                      ? null
                                      : index,
                                );
                              }
                            },
                          ),
                        ),
                      ),
                    ),
                    if (_selectedPieIndex != null &&
                        _selectedPieIndex! < totals.length)
                      Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            color: scheme.surface.withValues(alpha: 0.94),
                            border: Border.all(color: scheme.outline),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 9,
                                height: 9,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color:
                                      AppPalette
                                          .chartPalette[_selectedPieIndex! %
                                          AppPalette.chartPalette.length],
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                totals[_selectedPieIndex!].categoryName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                '${_plainPercent(totals[_selectedPieIndex!].percentage)} / ${formatKurus(amountToKurus(totals[_selectedPieIndex!].amount))}',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: scheme.onSurface.withValues(
                                    alpha: 0.6,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            for (var i = 0; i < totals.length; i++) ...[
              if (i > 0) const SizedBox(height: 8),
              Row(
                children: [
                  Container(
                    width: 11,
                    height: 11,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppPalette
                          .chartPalette[i % AppPalette.chartPalette.length],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          totals[i].categoryName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          _plainPercent(totals[i].percentage),
                          style: TextStyle(
                            fontSize: 11,
                            color: scheme.onSurface.withValues(alpha: 0.55),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    formatKurus(amountToKurus(totals[i].amount)),
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ],
          ],
        ],
      ),
    );
  }

  // --------------------------------------------------------------------
  // Section: household benchmarks
  // --------------------------------------------------------------------

  List<_BenchmarkRow> _benchmarkRows(List<TransactionCategoryTotal> totals) {
    final rows = <_BenchmarkRow>[];
    for (final entry in totals) {
      final benchmark = _matchBenchmark(entry.categoryName);
      if (benchmark == null) continue;
      final benchmarkKurus = benchmark * 100;
      final actualKurus = amountToKurus(entry.amount);
      if (actualKurus <= 0) continue;
      final deltaKurus = actualKurus - benchmarkKurus;
      final deltaPercent = benchmarkKurus > 0
          ? deltaKurus / benchmarkKurus * 100
          : 0.0;
      rows.add(
        _BenchmarkRow(
          categoryName: entry.categoryName,
          actualKurus: actualKurus,
          benchmarkKurus: benchmarkKurus,
          deltaKurus: deltaKurus,
          deltaPercent: deltaPercent,
        ),
      );
    }
    rows.sort(
      (first, second) =>
          second.deltaKurus.abs().compareTo(first.deltaKurus.abs()),
    );
    return rows.take(4).toList();
  }

  int? _matchBenchmark(String categoryName) {
    final key = categoryName.trim().toLowerCase();
    if (_householdBenchmarks.containsKey(key)) {
      return _householdBenchmarks[key];
    }
    for (final benchmarkKey in _householdBenchmarks.keys) {
      if (key.contains(benchmarkKey)) return _householdBenchmarks[benchmarkKey];
    }
    return null;
  }

  Widget _benchmarksCard(List<_BenchmarkRow> rows) {
    final scheme = Theme.of(context).colorScheme;
    return LedgerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Eyebrow('Benzer ailelere göre'),
                    const SizedBox(height: 6),
                    const Text(
                      'Karşılaştırmalı kategori bandı',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              const StampChip('Yaklaşık değer'),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Aşağıdaki rakamlar gerçek tüketici paneli verisi değildir; benzer büyüklükteki Türk aileleri için yaklaşık referans aralıklarıdır.',
            style: TextStyle(
              fontSize: 11.5,
              height: 1.5,
              color: scheme.onSurface.withValues(alpha: 0.55),
            ),
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) const SizedBox(height: 10),
            _benchmarkRow(rows[i]),
          ],
        ],
      ),
    );
  }

  Widget _benchmarkRow(_BenchmarkRow row) {
    final scheme = Theme.of(context).colorScheme;
    final exact = row.deltaKurus == 0;
    final above = row.deltaKurus > 0;
    final deltaColor = exact
        ? scheme.onSurface.withValues(alpha: 0.6)
        : above
        ? scheme.error
        : scheme.primary;
    final max = <int>[
      row.actualKurus,
      row.benchmarkKurus,
      1,
    ].reduce((a, b) => a > b ? a : b);

    Widget miniBar(String label, int value, Color color) {
      final percent = (value / max * 100).clamp(2.0, 100.0) / 100;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label.toUpperCase(),
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1,
                    color: scheme.onSurface.withValues(alpha: 0.55),
                  ),
                ),
              ),
              Text(
                formatKurus(value),
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: scheme.onSurface.withValues(alpha: 0.7),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: SizedBox(
              height: 8,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: Container(
                      color: scheme.onSurface.withValues(alpha: 0.07),
                    ),
                  ),
                  FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: percent,
                    heightFactor: 1,
                    child: Container(color: color),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.outline.withValues(alpha: 0.7)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  row.categoryName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    exact
                        ? Icons.drag_handle_rounded
                        : above
                        ? Icons.trending_up_rounded
                        : Icons.trending_down_rounded,
                    size: 14,
                    color: deltaColor,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    exact
                        ? 'Eşit'
                        : '${above ? '+' : '-'}${row.deltaPercent.round().abs()}% (${formatKurus(row.deltaKurus.abs())})',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: deltaColor,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          miniBar('Sen', row.actualKurus, scheme.primary),
          const SizedBox(height: 8),
          miniBar(
            'Benzer aile ortalaması',
            row.benchmarkKurus,
            scheme.tertiary,
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------------------------
  // Section: monthly summary share sheet
  // --------------------------------------------------------------------

  void _closeSummarySheet() {
    final navigator = _summaryNavigator;
    final route = _summaryRoute;
    _summaryNavigator = null;
    _summaryRoute = null;
    if (navigator != null && route != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (navigator.mounted && route.isActive) navigator.removeRoute(route);
      });
    }
  }

  Widget _monthlySummaryButton(TransactionSummary summary) {
    return SizedBox(
      width: double.infinity,
      child: FilledButton.tonalIcon(
        onPressed: () => _openMonthlySummarySheet(summary),
        icon: const Icon(Icons.share_rounded, size: 17),
        label: const Text('Aylık özet kartı'),
      ),
    );
  }

  void _openMonthlySummarySheet(TransactionSummary summary) {
    final incomeKurus = amountToKurus(summary.income);
    final expenseKurus = amountToKurus(summary.expense);
    final balanceKurus = amountToKurus(summary.balance);
    final topCategories = [...summary.categoryTotals]
      ..sort(
        (first, second) =>
            amountToKurus(second.amount).compareTo(amountToKurus(first.amount)),
      );
    final top3 = topCategories.take(3).toList();
    final biggest = top3.isNotEmpty ? top3.first : null;
    final savedRate = incomeKurus > 0
        ? (balanceKurus / incomeKurus * 100).round()
        : null;
    final period = _periodLabel(summary.periodStart);
    final shareText = _buildShareText(
      period: period,
      incomeKurus: incomeKurus,
      expenseKurus: expenseKurus,
      balanceKurus: balanceKurus,
      savedRate: savedRate,
      biggest: biggest,
      topCategories: top3,
    );

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) {
        _summaryNavigator = Navigator.of(sheetContext);
        _summaryRoute = ModalRoute.of(sheetContext);
        final scheme = Theme.of(sheetContext).colorScheme;
        String? feedback;
        return StatefulBuilder(
          builder: (context, setSheetState) => SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Aylık özet kartı',
                    style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: scheme.outline),
                      color: scheme.surface,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const StampChip('Cüzdan Koçu'),
                                  const SizedBox(height: 8),
                                  Text(
                                    period,
                                    style: const TextStyle(
                                      fontSize: 21,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Aile bütçesi özetin',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      color: scheme.onSurface.withValues(
                                        alpha: 0.6,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Icon(
                              Icons.account_balance_wallet_rounded,
                              color: scheme.primary,
                              size: 28,
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: StatTile(
                                label: 'Gelir',
                                value: formatKurus(incomeKurus),
                                valueColor: scheme.primary,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: StatTile(
                                label: 'Gider',
                                value: formatKurus(expenseKurus),
                                valueColor: scheme.tertiary,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: StatTile(
                                label: 'Net',
                                value: formatKurus(balanceKurus),
                                valueColor: balanceKurus >= 0
                                    ? scheme.primary
                                    : scheme.error,
                              ),
                            ),
                          ],
                        ),
                        if (biggest != null) ...[
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              color: scheme.tertiary.withValues(alpha: 0.14),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.workspace_premium_rounded,
                                  size: 18,
                                  color: scheme.tertiary,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'BU AYIN EN YÜKSEK KATEGORİSİ',
                                        style: TextStyle(
                                          fontSize: 9.5,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: 1,
                                          color: scheme.onSurface.withValues(
                                            alpha: 0.55,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        '${biggest.categoryName} — ${formatKurus(amountToKurus(biggest.amount))}',
                                        style: const TextStyle(
                                          fontSize: 14.5,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        if (top3.isNotEmpty) ...[
                          const SizedBox(height: 14),
                          Text(
                            'EN YÜKSEK 3 KATEGORİ',
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1,
                              color: scheme.onSurface.withValues(alpha: 0.55),
                            ),
                          ),
                          const SizedBox(height: 8),
                          for (final item in top3)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      item.categoryName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    '${formatKurus(amountToKurus(item.amount))} (${_plainPercent(item.percentage)})',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      color: scheme.onSurface.withValues(
                                        alpha: 0.6,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                        if (savedRate != null) ...[
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              color: scheme.primary.withValues(alpha: 0.08),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text.rich(
                                  TextSpan(
                                    text: 'Tasarruf oranı: ',
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                    children: [
                                      TextSpan(
                                        text: '%$savedRate',
                                        style: TextStyle(color: scheme.primary),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  "Gelirinin yaklaşık ${savedRate > 0 ? savedRate : 0}%'si bu ay kumbarada kaldı.",
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: scheme.onSurface.withValues(
                                      alpha: 0.6,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: 14),
                        const DashedDivider(),
                        const SizedBox(height: 8),
                        Center(
                          child: Text(
                            'cüzdan koçu · aile bütçe defteri',
                            style: TextStyle(
                              fontSize: 9.5,
                              letterSpacing: 1.6,
                              color: scheme.onSurface.withValues(alpha: 0.5),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            final copied = await _copySummaryText(shareText);
                            if (!context.mounted) return;
                            setSheetState(
                              () => feedback = copied
                                  ? 'Özet metni panoya kopyalandı.'
                                  : 'Metin kopyalanamadı, tekrar dener misin?',
                            );
                          },
                          icon: const Icon(Icons.copy_rounded, size: 16),
                          label: const Text('Metni kopyala'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Builder(
                          builder: (buttonContext) => FilledButton.icon(
                            onPressed: () async {
                              final copied = await _shareSummaryText(
                                shareText,
                                shareOrigin(buttonContext),
                              );
                              if (!context.mounted || copied == null) return;
                              setSheetState(
                                () => feedback = copied
                                    ? 'Özet metni panoya kopyalandı.'
                                    : 'Metin kopyalanamadı, tekrar dener misin?',
                              );
                            },
                            icon: const Icon(Icons.share_rounded, size: 16),
                            label: const Text('Paylaş'),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (feedback != null) ...[
                    const SizedBox(height: 8),
                    Semantics(liveRegion: true, child: Text(feedback!)),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  String _buildShareText({
    required String period,
    required int incomeKurus,
    required int expenseKurus,
    required int balanceKurus,
    required int? savedRate,
    required TransactionCategoryTotal? biggest,
    required List<TransactionCategoryTotal> topCategories,
  }) {
    final lines = <String>[
      '$period — Cüzdan Koçu özeti',
      'Gelir: ${formatKurus(incomeKurus)}',
      'Gider: ${formatKurus(expenseKurus)}',
      'Net: ${formatKurus(balanceKurus)}',
      if (savedRate != null) 'Tasarruf oranı: %$savedRate',
      if (biggest != null)
        'En yüksek kategori: ${biggest.categoryName} — ${formatKurus(amountToKurus(biggest.amount))}',
      if (topCategories.isNotEmpty) 'En yüksek kategoriler:',
      for (final item in topCategories)
        '• ${item.categoryName}: ${formatKurus(amountToKurus(item.amount))} (${_plainPercent(item.percentage)})',
    ];
    return lines.join('\n');
  }

  Future<bool> _copySummaryText(String text) async {
    try {
      await Clipboard.setData(ClipboardData(text: text));
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool?> _shareSummaryText(String text, Rect origin) async {
    try {
      await Share.share(text, sharePositionOrigin: origin);
      return null;
    } catch (_) {
      // Share unavailable: offer the same text via the clipboard.
      return _copySummaryText(text);
    }
  }

  String _periodLabel(String periodStart) {
    final date = istanbulWallTime(periodStart);
    if (date == null) return '';
    return DateFormat('MMMM y', 'tr_TR').format(date);
  }

  // --------------------------------------------------------------------
  // Small helpers
  // --------------------------------------------------------------------

  bool _isCurrentMonth(String iso, DateTime now) {
    final local = istanbulWallTime(iso);
    if (local == null) return false;
    return local.year == now.year && local.month == now.month;
  }

  double? _percentValue(String? value) {
    if (value == null) return null;
    final parsed = double.tryParse(value.replaceAll(',', '.'));
    return parsed;
  }

  String _formatUsedPercent(String? value) {
    final parsed = _percentValue(value);
    if (parsed == null) return 'Hedef yok';
    return '%${NumberFormat('#,##0.#', 'tr_TR').format(parsed)} kullanıldı';
  }

  String _plainPercent(String value) {
    final parsed = double.tryParse(value.replaceAll(',', '.'));
    if (parsed == null) return '%$value';
    return '%${NumberFormat('#,##0.#', 'tr_TR').format(parsed)}';
  }
}

// ----------------------------------------------------------------------
// Support types & widgets
// ----------------------------------------------------------------------

class _KidBadge {
  final String title;
  final String detail;
  final IconData icon;
  final bool earned;

  const _KidBadge({
    required this.title,
    required this.detail,
    required this.icon,
    required this.earned,
  });
}

class _BenchmarkRow {
  final String categoryName;
  final int actualKurus;
  final int benchmarkKurus;
  final int deltaKurus;
  final double deltaPercent;

  const _BenchmarkRow({
    required this.categoryName,
    required this.actualKurus,
    required this.benchmarkKurus,
    required this.deltaKurus,
    required this.deltaPercent,
  });
}

/// Diagonal stripe fill for the projection remainder (web uses a
/// repeating-linear-gradient at 45deg).
class _StripePainter extends CustomPainter {
  final Color base;

  const _StripePainter(this.base);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    final background = Paint()..color = base.withValues(alpha: 0.18);
    canvas.drawRect(Offset.zero & size, background);

    final stripe = Paint()
      ..color = base.withValues(alpha: 0.55)
      ..strokeWidth = 4
      ..style = PaintingStyle.stroke;
    const gap = 9.0;
    for (var x = -size.height; x < size.width + size.height; x += gap) {
      canvas.drawLine(
        Offset(x, size.height),
        Offset(x + size.height, 0),
        stripe,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _StripePainter oldDelegate) =>
      oldDelegate.base != base;
}

// ----------------------------------------------------------------------
// Onboarding tour dialog
// ----------------------------------------------------------------------

class _TourStep {
  final String eyebrow;
  final String title;
  final String body;
  final IconData icon;
  final String? ctaLabel;
  final String? ctaRoute;

  const _TourStep({
    required this.eyebrow,
    required this.title,
    required this.body,
    required this.icon,
    this.ctaLabel,
    this.ctaRoute,
  });
}

const List<_TourStep> _tourSteps = [
  _TourStep(
    eyebrow: 'Hoş geldin',
    title: "Cüzdan Koçu'nun mini turuna hazır mısın?",
    body:
        "30 saniyede uygulamanın 4 ana parçasını gezeceğiz: işlemler, koç sohbeti, hedefler ve dersler. İstediğin an atlayabilirsin.",
    icon: Icons.auto_awesome_rounded,
  ),
  _TourStep(
    eyebrow: '1. İşlemler',
    title: 'Gelir, gider ve fiş tek yerde toplanır',
    body:
        "Tek seferlik harcamayı, tekrarlayan ödemeyi veya bir fişin fotoğrafını İşlemler ekranından girersin. OCR fişi otomatik kategorize eder.",
    icon: Icons.receipt_long_rounded,
    ctaLabel: 'İşlemlere git',
    ctaRoute: '/transactions',
  ),
  _TourStep(
    eyebrow: '2. Koç sohbeti',
    title: 'Soru sor — koç verine bakarak cevaplar',
    body:
        "Sohbette 'Bu ay markete ne kadar harcadım?', 'Hedeflerimi göster' gibi sorular yazabilirsin. Koç senin verine erişir, başkasınınkine değil.",
    icon: Icons.chat_bubble_outline_rounded,
    ctaLabel: 'Sohbete git',
    ctaRoute: '/chat',
  ),
  _TourStep(
    eyebrow: '3. Hedefler ve zarflar',
    title: 'Tatil, eğitim, market — her hedef ve zarf burada',
    body:
        'Birikim hedefi belirli bir tutara ulaşmak için para ayırır; tasarruf hedefi bir gider kategorisini kontrollü azaltır. Zarflar ay başı bütçeyi parçalara böler.',
    icon: Icons.flag_rounded,
    ctaLabel: 'Hedeflere git',
    ctaRoute: '/goals',
  ),
  _TourStep(
    eyebrow: '4. Dersler',
    title: 'Finans Okulu kısa, somut anlatımlarla yanında',
    body:
        'Faiz, enflasyon, asgari ödeme gibi başlıkları sohbet üzerinden açar; çocuk modunda kumbara ve harçlık örnekleriyle gelir. Bu hafta sorusu da burada.',
    icon: Icons.menu_book_rounded,
    ctaLabel: 'Dersleri aç',
    ctaRoute: '/learn',
  ),
];

class _OnboardingTourDialog extends StatefulWidget {
  final void Function(String reason, String? route) onFinish;

  const _OnboardingTourDialog({required this.onFinish});

  @override
  State<_OnboardingTourDialog> createState() => _OnboardingTourDialogState();
}

class _OnboardingTourDialogState extends State<_OnboardingTourDialog> {
  final PageController _pageController = PageController();
  int _index = 0;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _goTo(int index) {
    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final step = _tourSteps[_index];
    final isLast = _index == _tourSteps.length - 1;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    color: scheme.primary.withValues(alpha: 0.1),
                  ),
                  child: Icon(step.icon, size: 24, color: scheme.primary),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Eyebrow(step.eyebrow),
                      const SizedBox(height: 4),
                      Text(
                        step.title,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          height: 1.2,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Turu kapat',
                  onPressed: () => widget.onFinish('skipped', null),
                  icon: const Icon(Icons.close_rounded, size: 19),
                ),
              ],
            ),
            const SizedBox(height: 4),
            SizedBox(
              height: 116,
              child: PageView.builder(
                controller: _pageController,
                itemCount: _tourSteps.length,
                onPageChanged: (index) => setState(() => _index = index),
                itemBuilder: (context, index) => Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Text(
                    _tourSteps[index].body,
                    style: TextStyle(
                      fontSize: 13.5,
                      height: 1.6,
                      color: scheme.onSurface.withValues(alpha: 0.75),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      for (var i = 0; i < _tourSteps.length; i++)
                        Container(
                          width: i == _index ? 22 : 6,
                          height: 6,
                          margin: const EdgeInsets.only(right: 5),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(999),
                            color: i == _index
                                ? scheme.primary
                                : scheme.onSurface.withValues(alpha: 0.25),
                          ),
                        ),
                    ],
                  ),
                ),
                if (step.ctaLabel != null && step.ctaRoute != null)
                  OutlinedButton(
                    onPressed: () =>
                        widget.onFinish('completed', step.ctaRoute),
                    child: Text(step.ctaLabel!),
                  ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: () {
                    if (isLast) {
                      widget.onFinish('completed', null);
                    } else {
                      _goTo(_index + 1);
                    }
                  },
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(isLast ? 'Turu bitir' : 'Sonraki'),
                      if (!isLast) ...[
                        const SizedBox(width: 4),
                        const Icon(Icons.arrow_forward_rounded, size: 15),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            if (_index == 0)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Center(
                  child: TextButton(
                    onPressed: () => widget.onFinish('skipped', null),
                    child: const Text('Şimdi atla'),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
