import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:cuzdan_kocu/core/api/api_exception.dart';
import 'package:cuzdan_kocu/core/auth/auth_controller.dart';
import 'package:cuzdan_kocu/core/auth/kid_mode.dart';
import 'package:cuzdan_kocu/core/format/date_format.dart';
import 'package:cuzdan_kocu/core/format/money.dart';
import 'package:cuzdan_kocu/core/handoff/chat_handoff.dart';
import 'package:cuzdan_kocu/core/models/finance_models.dart';
import 'package:cuzdan_kocu/core/models/misc_models.dart';
import 'package:cuzdan_kocu/core/storage/app_preferences.dart';
import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/core/widgets/app_page_scaffold.dart';
import 'package:cuzdan_kocu/core/widgets/feedback.dart';
import 'package:cuzdan_kocu/core/widgets/reveal.dart';
import 'package:cuzdan_kocu/core/widgets/state_views.dart';
import 'package:cuzdan_kocu/features/dashboard/application/dashboard_calculations.dart';
import 'package:cuzdan_kocu/features/dashboard/application/dashboard_insights_controller.dart';
import 'package:cuzdan_kocu/features/dashboard/application/dashboard_providers.dart';
import 'package:cuzdan_kocu/features/dashboard/presentation/dashboard_benchmarks.dart';
import 'package:cuzdan_kocu/features/dashboard/presentation/dashboard_envelopes.dart';
import 'package:cuzdan_kocu/features/dashboard/presentation/dashboard_goal_rail.dart';
import 'package:cuzdan_kocu/features/dashboard/presentation/dashboard_hero.dart';
import 'package:cuzdan_kocu/features/dashboard/presentation/dashboard_insight_card.dart';
import 'package:cuzdan_kocu/features/dashboard/presentation/dashboard_kid_badges.dart';
import 'package:cuzdan_kocu/features/dashboard/presentation/dashboard_onboarding_tour.dart';
import 'package:cuzdan_kocu/features/dashboard/presentation/dashboard_projection.dart';
import 'package:cuzdan_kocu/features/dashboard/presentation/dashboard_share_summary.dart';
import 'package:cuzdan_kocu/features/dashboard/presentation/dashboard_spending_pie.dart';
import 'package:cuzdan_kocu/features/dashboard/presentation/dashboard_stat_cards.dart';
import 'package:cuzdan_kocu/features/dashboard/presentation/dashboard_summary_status.dart';
import 'package:cuzdan_kocu/features/income_expense/presentation/income_expense_entry_button.dart';
import 'package:cuzdan_kocu/features/notifications/presentation/notifications.dart';

/// Panel tab: the household overview (web: /dashboard, view "overview").
/// Kid lite mode swaps in the kumbara view; see [_overview].
class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  static const Duration _tourDelay = Duration(milliseconds: 600);

  /// Returning to the tab reloads only after this long, so a dialog closing does not refetch.
  static const Duration _returnRefreshAfter = Duration(seconds: 20);

  DateTime _lastLoadAt = DateTime.now();
  bool? _wasTickerEnabled;
  bool _refreshingInsights = false;
  bool _tourScheduled = false;
  Timer? _tourTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _scheduleTour();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // go_router keeps inactive tabs mounted with TickerMode off. Turning it back on
    // is the mobile equivalent of the web page remounting on navigation.
    final enabled = TickerMode.valuesOf(context).enabled;
    final wasEnabled = _wasTickerEnabled;
    _wasTickerEnabled = enabled;
    final stale = DateTime.now().difference(_lastLoadAt) > _returnRefreshAfter;
    if (enabled && wasEnabled == false && stale) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_reload());
      });
    }
  }

  @override
  void dispose() {
    _tourTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isKid = ref.watch(isKidModeProvider);
    final summary = ref.watch(dashboardSummaryProvider);
    final transactions = ref.watch(dashboardTransactionsProvider);
    final subscriptions = ref.watch(dashboardSubscriptionsProvider);
    final goals = ref.watch(dashboardGoalsProvider);
    final progress = ref.watch(dashboardGoalProgressProvider);
    final insights = ref.watch(dashboardInsightsProvider);

    return AppPageScaffold(
      title: isKid ? 'Cüzdanım' : 'Panel',
      eyebrow: 'Cüzdan Koçu',
      actions: <Widget>[
        if (isKid) ...<Widget>[
          const IncomeExpenseEntryButton(),
          IconButton(
            tooltip: 'Hesap',
            icon: const Icon(Icons.person_outline),
            onPressed: () => context.push('/account'),
          ),
        ],
        const NotificationBell(),
      ],
      body: RefreshIndicator(
        onRefresh: _reload,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: summary.when<List<Widget>>(
            loading: () => const <Widget>[LoadingBlock()],
            error: (error, _) => <Widget>[
              ErrorState(message: _loadErrorMessage(error), onRetry: _reload),
            ],
            data: (data) => _overview(
              isKid: isKid,
              summary: data,
              transactions: transactions,
              subscriptions: subscriptions,
              goals: goals,
              progress: progress,
              insights: insights,
            ),
          ),
        ),
      ),
    );
  }

  /// Sections in web order: hero, empty hero, coach note, stats, then the adult
  /// planning cards. Kid mode shows the kumbara hero, the stats and a single nudge.
  List<Widget> _overview({
    required bool isKid,
    required TransactionSummary summary,
    required AsyncValue<List<Transaction>> transactions,
    required AsyncValue<List<Subscription>> subscriptions,
    required AsyncValue<List<SavingGoal>> goals,
    required AsyncValue<Map<String, SavingGoalProgress>> progress,
    required AsyncValue<List<ProactiveInsight>> insights,
  }) {
    final transactionList = transactions.value ?? const <Transaction>[];
    final subscriptionList = subscriptions.value ?? const <Subscription>[];
    final goalList = goals.value ?? const <SavingGoal>[];
    final incomeKurus = Money.fromApi(summary.income);
    final expenseKurus = Money.fromApi(summary.expense);
    final isEmpty =
        transactions.hasValue &&
        subscriptions.hasValue &&
        transactionList.isEmpty &&
        subscriptionList.isEmpty;
    final recurring = subscriptions.hasValue
        ? DashboardRecurringTotals.from(subscriptionList)
        : null;

    return <Widget>[
      Reveal(
        child: isKid
            ? DashboardKidBubble(
                incomeKurus: incomeKurus,
                expenseKurus: expenseKurus,
                badges: DashboardKidBadges(
                  transactions: transactionList,
                  goals: goalList,
                  incomeKurus: incomeKurus,
                  expenseKurus: expenseKurus,
                ),
              )
            : const DashboardLedgerHero(),
      ),
      const SizedBox(height: 16),
      if (isEmpty) ...<Widget>[
        DashboardEmptyHero(isKid: isKid),
        const SizedBox(height: 16),
      ],
      DashboardInsightCard(
        insights: insights,
        isRefreshing: _refreshingInsights,
        onRefresh: () => unawaited(_refreshInsights()),
        onRetry: () => ref.invalidate(dashboardInsightsProvider),
        onDismiss: _dismissInsight,
        onPlan: _startSmartPlan,
      ),
      const SizedBox(height: 16),
      DashboardStatGrid(summary: summary, recurring: recurring, isKid: isKid),
      const SizedBox(height: 16),
      if (isKid)
        const DashboardKidSuggestion()
      else ...<Widget>[
        DashboardEnvelopeBoard(summary: summary),
        const SizedBox(height: 16),
        DashboardGoalRail(
          goals: goalList,
          progress: progress.value ?? const <String, SavingGoalProgress>{},
          isLoading: !goals.hasValue && !goals.hasError,
          hasError: goals.hasError && !goals.hasValue,
          onRetry: () => ref.invalidate(dashboardGoalsProvider),
        ),
        const SizedBox(height: 16),
        DashboardMonthProjection(summary: summary, today: istanbulNow()),
        const SizedBox(height: 12),
        DashboardShareButton(summary: summary),
        const SizedBox(height: 16),
        DashboardSummaryStatus(summary: summary),
        const SizedBox(height: 16),
        DashboardSpendingPie(summary: summary),
        const SizedBox(height: 16),
        DashboardBenchmarks(categoryTotals: summary.categoryTotals),
      ],
    ];
  }

  /// Re-reads the overview. The materializer runs first, as on the web load path.
  /// `asReload` keeps the current figures on screen until the fresh ones arrive.
  Future<void> _reload() async {
    _lastLoadAt = DateTime.now();
    ref
      ..invalidate(dashboardMaterializeProvider, asReload: true)
      ..invalidate(dashboardSummaryProvider, asReload: true)
      ..invalidate(dashboardTransactionsProvider, asReload: true)
      ..invalidate(dashboardSubscriptionsProvider, asReload: true)
      ..invalidate(dashboardGoalsProvider, asReload: true)
      ..invalidate(dashboardGoalProgressProvider, asReload: true)
      ..invalidate(dashboardInsightsProvider, asReload: true);
    await Future.wait<void>(<Future<void>>[
      _settled(ref.read(dashboardSummaryProvider.future)),
      _settled(ref.read(dashboardTransactionsProvider.future)),
      _settled(ref.read(dashboardSubscriptionsProvider.future)),
      _settled(ref.read(dashboardGoalsProvider.future)),
      _settled(ref.read(dashboardGoalProgressProvider.future)),
      _settled(ref.read(dashboardInsightsProvider.future)),
    ]);
  }

  void _scheduleTour() {
    if (_tourScheduled) return;
    final userId = ref.read(authControllerProvider).identity?.id;
    if (userId == null || ref.read(isKidModeProvider)) return;
    final preferences = ref.read(sharedPreferencesProvider);
    final storageKey = onboardingTourStorageKey(userId);
    if (preferences.getString(storageKey) != null) return;
    _tourScheduled = true;
    _tourTimer = Timer(_tourDelay, () {
      if (!mounted) return;
      unawaited(
        showOnboardingTour(
          context: context,
          preferences: preferences,
          storageKey: storageKey,
          onOpenRoute: (route) {
            if (mounted) context.go(route);
          },
        ),
      );
    });
  }

  Future<void> _refreshInsights() async {
    setState(() => _refreshingInsights = true);
    try {
      await ref.read(dashboardInsightsProvider.notifier).refresh();
    } on ApiException catch (error) {
      _showError(error.message);
    } finally {
      if (mounted) setState(() => _refreshingInsights = false);
    }
  }

  void _dismissInsight(ProactiveInsight insight) {
    final messenger = ScaffoldMessenger.of(context);
    final palette = context.palette;
    final notifier = ref.read(dashboardInsightsProvider.notifier);
    notifier.dismiss(
      insight,
      onFailure: (message) => messenger.showSnackBar(
        SnackBar(content: Text(message), backgroundColor: palette.destructive),
      ),
    );
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: const Text('Koç notu kapatıldı.'),
          duration: dashboardInsightUndoWindow,
          action: SnackBarAction(
            label: 'Geri al',
            onPressed: () => notifier.undo(insight.id),
          ),
        ),
      );
  }

  void _startSmartPlan() {
    ref.read(pendingChatMessageProvider.notifier).queue(dashboardSmartPlanPrompt);
    context.go('/chat');
  }

  void _showError(String message) {
    if (!mounted) return;
    showAppMessage(context, message, isError: true);
  }
}

Future<void> _settled(Future<Object?> future) =>
    future.then<void>((_) {}, onError: (Object _) {});

String _loadErrorMessage(Object error) {
  if (error is ApiException) return error.message;
  return 'Bütçe verileri yüklenemedi, biraz sonra tekrar dener misin?';
}
