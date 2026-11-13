import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/api/api_exception.dart';
import '../../core/format/tl_format.dart';
import '../../core/theme/app_palette.dart';
import '../../models/category.dart';
import '../../models/goal.dart';
import '../../models/insight.dart';
import '../../models/subscription.dart';
import '../../models/transaction.dart';
import '../../state/app_state.dart';
import '../../widgets/charts.dart';
import '../../widgets/insight_banner.dart';
import '../../widgets/ledger.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({
    super.key,
    required this.onOpenTransactions,
    required this.onOpenGoals,
    required this.onOpenChat,
    required this.onOpenLearn,
    required this.onOpenFamily,
    required this.onOpenIncomeExpense,
    required this.onOpenAccount,
  });

  final void Function({String? mode}) onOpenTransactions;
  final void Function({String? tab, String? goalId, String? envelopeSlug})
  onOpenGoals;
  final VoidCallback onOpenChat;
  final VoidCallback onOpenLearn;
  final VoidCallback onOpenFamily;
  final VoidCallback onOpenIncomeExpense;
  final VoidCallback onOpenAccount;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  bool _loading = true;
  String? _error;
  List<Transaction> _transactions = const [];
  List<Category> _categories = const [];
  TransactionSummary? _summary;
  List<Subscription> _subscriptions = const [];
  List<SavingGoal> _goals = const [];
  Map<String, SavingGoalProgress> _progress = const {};
  List<ProactiveInsight> _insights = const [];
  bool _refreshingInsights = false;
  int _seenBusVersion = -1;
  String? _seenUser;
  bool _onboardingScheduled = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final bus = context.watch<RefreshBus>();
    final state = context.watch<AppState>();
    if (bus.version != _seenBusVersion ||
        state.effectiveUser?.id != _seenUser) {
      _seenBusVersion = bus.version;
      _seenUser = state.effectiveUser?.id;
      WidgetsBinding.instance.addPostFrameCallback((_) => _load());
    }
  }

  Future<void> _load() async {
    if (!mounted) return;
    final state = context.read<AppState>();
    setState(() {
      if (_summary == null) _loading = true;
      _error = null;
    });
    try {
      try {
        await state.api.materializeRecurring();
      } catch (_) {
        // Materialization failure should not block the dashboard.
      }
      final txFuture = state.api.transactions();
      final categoriesFuture = state.api.categories();
      final summaryFuture = state.api.summary();
      final subscriptionsFuture = state.api.subscriptions();
      final goalsFuture = state.api.goals(status: 'active');
      final insightsFuture = state.api.insights();

      final transactions = await txFuture;
      final categories = await categoriesFuture;
      final summary = await summaryFuture;
      final subscriptions = await subscriptionsFuture;
      final goals = await goalsFuture;
      final insights = await insightsFuture;

      final progress = <String, SavingGoalProgress>{};
      for (final goal in goals) {
        try {
          progress[goal.id] = await state.api.goalProgress(goal.id);
        } catch (_) {
          // A single goal progress failure should not blank the dashboard.
        }
      }

      if (!mounted) return;
      setState(() {
        _transactions = transactions;
        _categories = categories;
        _summary = summary;
        _subscriptions = subscriptions;
        _goals = goals;
        _progress = progress;
        _insights = insights.where((i) => !i.isDismissed).toList();
        _loading = false;
      });
      _maybeShowOnboarding();
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Bütçe verileri yüklenemedi, biraz sonra tekrar dener misin?';
        _loading = false;
      });
    }
  }

  void _maybeShowOnboarding() {
    if (_onboardingScheduled || !mounted) return;
    final state = context.read<AppState>();
    if (state.isKid || state.onboardingSeen) return;
    _onboardingScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      showDialog<void>(
        context: context,
        builder: (context) => const OnboardingTourDialog(),
      ).then((_) => state.markOnboardingSeen());
    });
  }

  Future<void> _refreshInsights() async {
    final state = context.read<AppState>();
    setState(() => _refreshingInsights = true);
    try {
      final insights = await state.api.refreshInsights();
      if (!mounted) return;
      setState(() {
        _insights = insights.where((i) => !i.isDismissed).toList();
      });
    } on ApiException catch (error) {
      if (mounted) showAppSnack(context, error.message);
    } finally {
      if (mounted) setState(() => _refreshingInsights = false);
    }
  }

  Future<void> _dismissInsight(ProactiveInsight insight) async {
    final state = context.read<AppState>();
    setState(() {
      _insights = _insights.where((i) => i.id != insight.id).toList();
    });
    try {
      await state.api.dismissInsight(insight.id);
      if (!mounted) return;
      showAppSnack(
        context,
        'Koç notu kapatıldı.',
        action: SnackBarAction(
          label: 'Geri al',
          onPressed: () async {
            await state.api.refreshInsights();
            await _load();
          },
        ),
      );
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _insights = [..._insights, insight]);
      showAppSnack(context, error.message);
    }
  }

  void _openPlanChat() {
    final state = context.read<AppState>();
    state.setPendingChat(
      PendingChat(
        message:
            'Akıllı hedef planı çıkar. Son harcamalarıma bakıp nereden kısabileceğimi '
            've hangi birikim hedefini açabileceğimi öner.',
        source: 'dashboard',
        title: 'Akıllı hedef planı',
        createdAt: DateTime.now(),
      ),
    );
    widget.onOpenChat();
  }

  void _openInsightAction(ProactiveInsight insight) {
    final type = insight.insightType;
    if (type == 'upcoming_recurring' || type == 'receipt_activity') {
      widget.onOpenTransactions();
    } else if (type.contains('goal') ||
        type == 'savings_opportunity' ||
        type == 'category_overspending' ||
        type == 'spending_spike') {
      widget.onOpenGoals();
    }
  }

  String _categoryName(String? id) {
    if (id == null) return 'Kategorisiz';
    for (final category in _categories) {
      if (category.id == id) return category.name;
    }
    return 'Kategorisiz';
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final palette = AppPalette.of(context);
    if (_loading) {
      return const Center(
        child: LoadingBlock(label: 'Bütçe defteri açılıyor...'),
      );
    }
    if (_error != null && _summary == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: ErrorNote(_error!, onRetry: _load),
        ),
      );
    }
    final summary = _summary;
    final isKid = state.isKid;
    final empty = _transactions.isEmpty && _subscriptions.isEmpty;
    final insights = _insights;
    final firstInsight = insights.isEmpty ? null : insights.first;

    return RefreshIndicator(
      onRefresh: _load,
      color: palette.primary,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 30),
        children: [
          _Greeting(state: state),
          const SizedBox(height: 12),
          _HeroCard(
            state: state,
            summary: summary,
            isKid: isKid,
            onOpenChat: widget.onOpenChat,
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            ErrorNote(_error!, onRetry: _load),
          ],
          const SizedBox(height: 14),
          InsightBanner(
            insight: firstInsight,
            extraCount: insights.length > 1 ? insights.length - 1 : 0,
            loading: _refreshingInsights,
            onRefresh: _refreshInsights,
            onDismiss: firstInsight == null
                ? () {}
                : () => _dismissInsight(firstInsight),
            onAction: firstInsight == null
                ? () {}
                : () => _openInsightAction(firstInsight),
            onPlan: _openPlanChat,
          ),
          const SizedBox(height: 16),
          if (summary != null)
            _StatsGrid(
              summary: summary,
              subscriptions: _subscriptions,
              isKid: isKid,
            ),
          if (!isKid && summary?.riskyCategory != null) ...[
            const SizedBox(height: 10),
            _RiskyCategoryCard(risky: summary!.riskyCategory!),
          ],
          const SizedBox(height: 16),
          if (empty) ...[
            _EmptyHero(
              isKid: isKid,
              onAddTransaction: () => widget.onOpenTransactions(),
              onReceipt: () => widget.onOpenTransactions(mode: 'receipt'),
              onChat: widget.onOpenChat,
            ),
            const SizedBox(height: 16),
          ],
          if (isKid) ...[
            _KidBadges(
              transactions: _transactions,
              summary: summary,
              goals: _goals,
              startedLessons: state.startedLessons.length,
            ),
            const SizedBox(height: 14),
            _KidCoachCard(onOpenChat: widget.onOpenChat),
          ] else ...[
            if (summary != null) ...[
              _EnvelopeBoard(summary: summary, onOpenGoals: widget.onOpenGoals),
              const SizedBox(height: 14),
              _GoalsRail(
                goals: _goals,
                progress: _progress,
                onOpenGoals: widget.onOpenGoals,
              ),
              const SizedBox(height: 14),
              _ProjectionCard(summary: summary),
              const SizedBox(height: 14),
              _SummaryTrends(summary: summary),
              const SizedBox(height: 14),
              _RecurringImpactCard(subscriptions: _subscriptions),
              const SizedBox(height: 14),
              _SpendingCard(summary: summary),
              const SizedBox(height: 14),
              _BenchmarksCard(summary: summary),
              const SizedBox(height: 14),
              _ShareCardButton(summary: summary),
              const SizedBox(height: 14),
            ],
          ],
          _RecentTransactions(
            transactions: _transactions,
            categoryName: _categoryName,
            onOpenTransactions: widget.onOpenTransactions,
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: widget.onOpenIncomeExpense,
                  icon: const Icon(Icons.swap_vert, size: 17),
                  label: const Text('Gelir/Gider'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: widget.onOpenLearn,
                  icon: const Icon(Icons.menu_book_outlined, size: 17),
                  label: const Text('Finans Okulu'),
                ),
              ),
            ],
          ),
          if (state.canManageFamily) ...[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: widget.onOpenFamily,
              icon: const Icon(Icons.groups_outlined, size: 17),
              label: const Text('Aile sayfasını aç'),
            ),
          ],
          const SizedBox(height: 12),
          Center(
            child: Text(
              'Cüzdan Koçu finansal danışman değildir; bilgilendirir ve simüle eder.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(fontSize: 10.5),
            ),
          ),
        ],
      ),
    );
  }
}

class _Greeting extends StatelessWidget {
  const _Greeting({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final now = TlFormat.nowIstanbul();
    final firstName = state.displayName.split(' ').first;
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'MERHABA, ${firstName.toUpperCase()}',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: palette.mutedForeground,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                state.isKid ? 'Cüzdanın bugün nasıl?' : 'Bütçe sayfan hazır.',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
            ],
          ),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              TlFormat.date(TlFormat.toApiDate(now)),
              style: Theme.of(context).textTheme.labelSmall,
            ),
            const SizedBox(height: 2),
            Text(
              TlFormat.weekday(now),
              style: Theme.of(context).textTheme.labelSmall
                  ?.copyWith(color: palette.mutedForeground),
            ),
          ],
        ),
      ],
    );
  }
}

class _HeroCard extends StatelessWidget {
  const _HeroCard({
    required this.state,
    required this.summary,
    required this.isKid,
    required this.onOpenChat,
  });

  final AppState state;
  final TransactionSummary? summary;
  final bool isKid;
  final VoidCallback onOpenChat;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final income = summary?.income ?? '0';
    final expense = summary?.expense ?? '0';
    final balance = summary?.balance ?? '0';
    if (isKid) {
      return ReceiptTape(
        padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: palette.accent.withValues(alpha: 0.22),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.savings_outlined,
                    color: palette.accent,
                    size: 25,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const StampLabel('Kumbaranın özeti', rotate: false),
                      const SizedBox(height: 4),
                      Text(
                        'Bu ay cüzdanında',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            MoneyText(
              TlFormat.money(balance),
              size: 36,
              color: palette.primary,
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _KidTile(
                    label: 'Kumbaraya giren',
                    value: TlFormat.money(income),
                    color: palette.savings,
                    icon: Icons.arrow_downward,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _KidTile(
                    label: 'Harcadığın',
                    value: TlFormat.money(expense),
                    color: palette.accent,
                    icon: Icons.arrow_upward,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextButton.icon(
              onPressed: onOpenChat,
              icon: const Icon(Icons.auto_awesome, size: 16),
              label: const Text('Koça bir şey sor'),
            ),
          ],
        ),
      );
    }
    return LedgerSheet(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const StampLabel('Gerçek veri defteri', icon: Icons.receipt_long),
              const Spacer(),
              StatusPill(
                label: state.effectiveUser?.roleLabel ?? 'Hesap',
                color: palette.primary,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text('Bu ay net durum', style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 2),
          MoneyText(
            TlFormat.money(balance),
            size: 36,
            color: (TlFormat.parseKurus(balance) < 0)
                ? palette.destructive
                : palette.primary,
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _HeroMetric(
                  label: 'Gelir',
                  value: TlFormat.money(income),
                  color: palette.savings,
                  icon: Icons.south_west,
                ),
              ),
              Container(width: 1, height: 34, color: palette.border),
              const SizedBox(width: 12),
              Expanded(
                child: _HeroMetric(
                  label: 'Gider',
                  value: TlFormat.money(expense),
                  color: palette.accent,
                  icon: Icons.north_east,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '${TlFormat.monthYear(TlFormat.nowIstanbul())} · '
            'Zarf limitlerin ve tekrarlayan kayıtların dahil.',
            style: Theme.of(context).textTheme.labelSmall
                ?.copyWith(color: palette.mutedForeground),
          ),
        ],
      ),
    );
  }
}

class _HeroMetric extends StatelessWidget {
  const _HeroMetric({
    required this.label,
    required this.value,
    required this.color,
    required this.icon,
  });

  final String label;
  final String value;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 15, color: color),
        const SizedBox(width: 6),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: Theme.of(context).textTheme.labelSmall),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  value,
                  style: Theme.of(context).textTheme.titleLarge
                      ?.copyWith(color: color, fontSize: 15),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _KidTile extends StatelessWidget {
  const _KidTile({
    required this.label,
    required this.value,
    required this.color,
    required this.icon,
  });

  final String label;
  final String value;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(height: 4),
          Text(label, style: Theme.of(context).textTheme.labelSmall),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(color: palette.foreground, fontSize: 15),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatsGrid extends StatelessWidget {
  const _StatsGrid({
    required this.summary,
    required this.subscriptions,
    required this.isKid,
  });

  final TransactionSummary summary;
  final List<Subscription> subscriptions;
  final bool isKid;

  @override
  Widget build(BuildContext context) {
    final recurringIncome = subscriptions
        .where((s) => s.isActive && s.isIncome)
        .fold<double>(
          0,
          (sum, s) => sum + (double.tryParse(s.monthlyEquivalent) ?? 0),
        );
    final recurringExpense = subscriptions
        .where((s) => s.isActive && s.isExpense)
        .fold<double>(
          0,
          (sum, s) => sum + (double.tryParse(s.monthlyEquivalent) ?? 0),
        );
    final netRecurring = recurringIncome - recurringExpense;
    final items = isKid
        ? <Widget>[
            EnvelopeCard(
              label: 'Bu ay biriktirdiğin',
              value: TlFormat.money(summary.balance),
              detail: 'Gelir eksi gider',
              icon: Icons.savings_outlined,
              tone: EnvelopeTone.savings,
            ),
            EnvelopeCard(
              label: 'Bu ay harcadığın',
              value: TlFormat.money(summary.expense),
              detail: 'Tüm harcamalar',
              icon: Icons.shopping_bag_outlined,
              tone: EnvelopeTone.accent,
            ),
            EnvelopeCard(
              label: 'Cüzdanda kalan',
              value: TlFormat.money(summary.remainingBudget),
              detail: 'Zarf limitlerinden kalan',
              icon: Icons.account_balance_wallet_outlined,
              tone: EnvelopeTone.neutral,
            ),
          ]
        : <Widget>[
            EnvelopeCard(
              label: 'Bu ay bütçelenen',
              value: TlFormat.money(summary.budgetedMonth),
              detail: 'Zarf limitlerinin toplamı',
              icon: Icons.inventory_2_outlined,
              tone: EnvelopeTone.neutral,
            ),
            EnvelopeCard(
              label: 'Bu ay harcanan',
              value: TlFormat.money(summary.spentMonth),
              detail: 'Zarf kategorilerinde',
              icon: Icons.receipt_long_outlined,
              tone: EnvelopeTone.accent,
            ),
            EnvelopeCard(
              label: 'Kalan bütçe',
              value: TlFormat.money(summary.remainingBudget),
              detail: 'Ay sonuna kadar',
              icon: Icons.account_balance_wallet_outlined,
              tone: EnvelopeTone.primary,
            ),
            EnvelopeCard(
              label: 'Tekrarlayan net',
              value: TlFormat.moneyFromKurus(netRecurring.round()),
              detail: 'Gelir ve gider etkisi',
              icon: Icons.repeat,
              tone: EnvelopeTone.savings,
            ),
          ];
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      childAspectRatio: isKid ? 1.55 : 1.5,
      children: items,
    );
  }
}

class _RiskyCategoryCard extends StatelessWidget {
  const _RiskyCategoryCard({required this.risky});

  final RiskyCategory risky;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final budget = TlFormat.parseKurus(risky.budget);
    final spent = TlFormat.parseKurus(risky.spent);
    final ratio = budget <= 0 ? 0.0 : (spent / budget).clamp(0.0, 1.5);
    return LedgerSheet(
      padding: const EdgeInsets.all(13),
      borderColor: palette.warning.withValues(alpha: 0.5),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: palette.warning.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(
              Icons.warning_amber_outlined,
              size: 20,
              color: palette.warning,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Riskli zarf: ${risky.label}',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 3),
                ProgressTrack(
                  value: ratio.toDouble(),
                  color: palette.warning,
                  height: 6,
                ),
                const SizedBox(height: 3),
                Text(
                  'Harcanan ${TlFormat.money(risky.spent)} / '
                  'limit ${TlFormat.money(risky.budget)} · '
                  'kalan ${TlFormat.money(risky.remaining)}',
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyHero extends StatelessWidget {
  const _EmptyHero({
    required this.isKid,
    required this.onAddTransaction,
    required this.onReceipt,
    required this.onChat,
  });

  final bool isKid;
  final VoidCallback onAddTransaction;
  final VoidCallback onReceipt;
  final VoidCallback onChat;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return LedgerSheet(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          StampLabel(
            isKid ? 'Hoş geldin' : 'Yeni başlangıç',
            icon: Icons.waving_hand_outlined,
          ),
          const SizedBox(height: 8),
          Text(
            isKid
                ? 'İlk hareketini ekle, kumbaranı büyüt.'
                : 'Defterin boş; ilk kaydı birlikte atalım.',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 4),
          Text(
            isKid
                ? 'Harçlığını veya bir harcamanı yaz. Koç da sana yol gösterir.'
                : 'Manuel işlem ekleyebilir, fiş tarayabilir veya koça sorabilirsin.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                onPressed: onAddTransaction,
                icon: const Icon(Icons.add, size: 17),
                label: Text(isKid ? 'Hareket ekle' : 'İşlem ekle'),
              ),
              OutlinedButton.icon(
                onPressed: onReceipt,
                icon: const Icon(Icons.document_scanner_outlined, size: 17),
                label: const Text('Fiş tara'),
              ),
              TextButton.icon(
                onPressed: onChat,
                icon: const Icon(Icons.chat_bubble_outline, size: 16),
                label: Text(isKid ? 'Koça sor' : 'Sohbette sor'),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Demo verisi yüklemek için hesap menüsünden çıkıp demo hesapla giriş yapabilirsin.',
            style: Theme.of(context).textTheme.labelSmall
                ?.copyWith(color: palette.mutedForeground),
          ),
        ],
      ),
    );
  }
}

class _EnvelopeBoard extends StatelessWidget {
  const _EnvelopeBoard({required this.summary, required this.onOpenGoals});

  final TransactionSummary summary;
  final void Function({String? tab, String? goalId, String? envelopeSlug})
  onOpenGoals;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final envelopes = summary.activeEnvelopes.toList()
      ..sort((a, b) {
        int rank(BudgetEnvelope e) {
          if (e.isOver) return 0;
          if (e.isWatch) return 1;
          if (e.isSavingsGoal) return 2;
          return 3;
        }

        return rank(a).compareTo(rank(b));
      });
    final visible = envelopes.take(4).toList();
    return LedgerSheet(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(
            eyebrow: 'Zarf bütçesi',
            title: 'Aylık limitler',
            trailing: TextButton(
              onPressed: () => onOpenGoals(tab: 'zarflar'),
              child: Text(
                envelopes.length > 4 ? 'Tümü +${envelopes.length - 4}' : 'Tümü',
              ),
            ),
          ),
          const SizedBox(height: 10),
          if (visible.isEmpty)
            Text(
              'Zarf verisi oluşunca burada kısa bir liste görünür.',
              style: Theme.of(context).textTheme.bodySmall,
            )
          else
            ...visible.map((envelope) {
              final statusColor = envelope.isOver
                  ? palette.destructive
                  : envelope.isWatch
                  ? palette.warning
                  : envelope.isSavingsGoal
                  ? palette.savings
                  : palette.primary;
              final statusLabel = envelope.isOver
                  ? 'Aşıldı'
                  : envelope.isWatch
                  ? 'Dikkat'
                  : envelope.isSavingsGoal
                  ? 'Birikim'
                  : 'Rahat';
              return InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () =>
                    onOpenGoals(tab: 'zarflar', envelopeSlug: envelope.slug),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              envelope.label,
                              style: Theme.of(context).textTheme.titleSmall,
                            ),
                          ),
                          StatusPill(label: statusLabel, color: statusColor),
                          const SizedBox(width: 6),
                          Text(
                            envelope.usedPercent == null
                                ? '—'
                                : '%${envelope.usedPercent!.replaceAll('.', ',')}',
                            style: Theme.of(context).textTheme.labelSmall,
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      ProgressTrack(
                        value: envelope.progress,
                        color: statusColor,
                        height: 6,
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Text(
                            'Limit ${TlFormat.money(envelope.budget)}',
                            style: Theme.of(context).textTheme.labelSmall,
                          ),
                          const Spacer(),
                          Text(
                            'Kalan ${TlFormat.money(envelope.remaining)}',
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(
                                  color: envelope.isOver
                                      ? palette.destructive
                                      : palette.foreground,
                                  fontWeight: FontWeight.w600,
                                ),
                          ),
                        ],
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

class _GoalsRail extends StatelessWidget {
  const _GoalsRail({
    required this.goals,
    required this.progress,
    required this.onOpenGoals,
  });

  final List<SavingGoal> goals;
  final Map<String, SavingGoalProgress> progress;
  final void Function({String? tab, String? goalId, String? envelopeSlug})
  onOpenGoals;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          eyebrow: 'Akıllı hedefler',
          title: 'Birikim ve tasarruf',
          trailing: TextButton(
            onPressed: () => onOpenGoals(tab: 'hedefler'),
            child: const Text('Hedefleri aç'),
          ),
        ),
        const SizedBox(height: 8),
        if (goals.isEmpty)
          Text(
            'Aktif hedef yok. Birikim veya tasarruf hedefi oluşturarak başlayabilirsin.',
            style: Theme.of(context).textTheme.bodySmall,
          )
        else
          SizedBox(
            height: 142,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: goals.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final goal = goals[index];
                final goalProgress = progress[goal.id];
                final color = goal.isAccumulation
                    ? palette.savings
                    : palette.warning;
                return SizedBox(
                  width: 220,
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: palette.card,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: palette.border),
                    ),
                    child: InkWell(
                      onTap: () =>
                          onOpenGoals(tab: 'hedefler', goalId: goal.id),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              StatusPill(
                                label: goal.isAccumulation
                                    ? 'Birikim'
                                    : 'Tasarruf',
                                color: color,
                              ),
                              const Spacer(),
                              Text(
                                goal.statusLabel,
                                style: Theme.of(context).textTheme.labelSmall,
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            goal.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                          const Spacer(),
                          ProgressTrack(
                            value: goal.progressRatio,
                            color: color,
                            height: 6,
                          ),
                          const SizedBox(height: 5),
                          Text(
                            goal.isAccumulation
                                ? 'Kalan ${TlFormat.moneyFromKurus((TlFormat.parseKurus(goal.targetAmount ?? '0') - TlFormat.parseKurus(goal.currentAmount)).clamp(0, 1 << 62).toInt())}'
                                : 'Kalan limit ${TlFormat.money(goalProgress?.remainingLimit ?? goal.targetSpendingAmount)}',
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(color: palette.mutedForeground),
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

class _ProjectionCard extends StatelessWidget {
  const _ProjectionCard({required this.summary});

  final TransactionSummary summary;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final now = TlFormat.nowIstanbul();
    final daysInMonth = DateTime(now.year, now.month + 1, 0).day;
    final elapsed = now.day.clamp(1, daysInMonth);
    final expense = (double.tryParse(summary.expense) ?? 0);
    final projected = expense / elapsed * daysInMonth;
    final remaining = double.tryParse(summary.remainingBudget) ?? 0;
    final daysLeft = (daysInMonth - elapsed).clamp(0, daysInMonth);
    final safeDaily = daysLeft == 0 ? 0.0 : remaining / daysLeft;
    final over =
        projected > (double.tryParse(summary.budgetedMonth) ?? 0) &&
        (double.tryParse(summary.budgetedMonth) ?? 0) > 0;
    return LedgerSheet(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionHeader(
            eyebrow: 'Ay sonu projeksiyonu',
            title: 'Bu ay sonu ne olur?',
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _ProjectionTile(
                  label: 'Mevcut hızla',
                  value: TlFormat.moneyFromKurus(projected.round()),
                  detail: 'Tahmini ay sonu gideri',
                  color: over ? palette.destructive : palette.primary,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _ProjectionTile(
                  label: 'Güvenli günlük tempo',
                  value: TlFormat.moneyFromKurus(safeDaily.round()),
                  detail: daysLeft == 0
                      ? 'Ay bugün kapanıyor'
                      : '$daysLeft gün kaldı',
                  color: palette.savings,
                ),
              ),
            ],
          ),
          if (over) ...[
            const SizedBox(height: 8),
            Text(
              'Mevcut tempo aylık bütçeyi aşıyor. Harcama hızını biraz yavaşlatmak iyi olabilir.',
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: palette.destructive),
            ),
          ],
          const SizedBox(height: 4),
          Text(
            'Bu bir tahmindir; kesinleşmiş borç veya taahhüt değildir.',
            style: Theme.of(context).textTheme.labelSmall
                ?.copyWith(color: palette.mutedForeground),
          ),
        ],
      ),
    );
  }
}

class _ProjectionTile extends StatelessWidget {
  const _ProjectionTile({
    required this.label,
    required this.value,
    required this.detail,
    required this.color,
  });

  final String label;
  final String value;
  final String detail;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.labelSmall),
          const SizedBox(height: 3),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(color: color, fontSize: 16),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            detail,
            style: Theme.of(context).textTheme.labelSmall
                ?.copyWith(color: palette.mutedForeground, fontSize: 9.5),
          ),
        ],
      ),
    );
  }
}

class _SummaryTrends extends StatelessWidget {
  const _SummaryTrends({required this.summary});

  final TransactionSummary summary;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return LedgerSheet(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionHeader(
            eyebrow: 'Eğilim',
            title: 'Geçen ayla karşılaştırma',
          ),
          const SizedBox(height: 10),
          _TrendRow(
            label: 'Gider eğilimi',
            value: summary.expenseChangePercent,
            positiveIsGood: false,
          ),
          const SizedBox(height: 6),
          _TrendRow(
            label: 'Gelir eğilimi',
            value: summary.incomeChangePercent,
            positiveIsGood: true,
          ),
          const SizedBox(height: 12),
          ComparisonBars(
            leftLabel: 'Bu ay gider',
            leftValue: double.tryParse(summary.expense) ?? 0,
            rightLabel: 'Geçen ay',
            rightValue: double.tryParse(summary.previousExpense) ?? 0,
            leftColor: palette.accent,
            rightColor: palette.mutedForeground,
          ),
          const SizedBox(height: 6),
          ComparisonBars(
            leftLabel: 'Bu ay gelir',
            leftValue: double.tryParse(summary.income) ?? 0,
            rightLabel: 'Geçen ay',
            rightValue: double.tryParse(summary.previousIncome) ?? 0,
            leftColor: palette.primary,
            rightColor: palette.mutedForeground,
          ),
        ],
      ),
    );
  }
}

class _TrendRow extends StatelessWidget {
  const _TrendRow({
    required this.label,
    required this.value,
    required this.positiveIsGood,
  });

  final String label;
  final String? value;
  final bool positiveIsGood;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final numeric = value == null
        ? null
        : double.tryParse(value!.replaceAll(',', '.'));
    final good = numeric == null ? null : (numeric >= 0) == positiveIsGood;
    final color = good == null
        ? palette.mutedForeground
        : good
        ? palette.savings
        : palette.warning;
    return Row(
      children: [
        Expanded(
          child: Text(label, style: Theme.of(context).textTheme.bodySmall),
        ),
        StatusPill(
          label: numeric == null
              ? 'Geçen ay verisi yok'
              : numeric == 0
              ? 'Geçen ayla aynı'
              : '${TlFormat.percent(value)} · ${numeric > 0 ? 'arttı' : 'azaldı'}',
          color: color,
        ),
      ],
    );
  }
}

class _RecurringImpactCard extends StatelessWidget {
  const _RecurringImpactCard({required this.subscriptions});

  final List<Subscription> subscriptions;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final active = subscriptions.where((s) => s.isActive).toList();
    if (active.isEmpty) return const SizedBox.shrink();
    final income = active
        .where((s) => s.isIncome)
        .fold<double>(
          0,
          (sum, s) => sum + (double.tryParse(s.monthlyEquivalent) ?? 0),
        );
    final expense = active
        .where((s) => s.isExpense)
        .fold<double>(
          0,
          (sum, s) => sum + (double.tryParse(s.monthlyEquivalent) ?? 0),
        );
    final sorted = [...active]
      ..sort(
        (a, b) => (double.tryParse(b.monthlyEquivalent) ?? 0).compareTo(
          double.tryParse(a.monthlyEquivalent) ?? 0,
        ),
      );
    final maxValue = sorted.isEmpty
        ? 1.0
        : (double.tryParse(sorted.first.monthlyEquivalent) ?? 1.0);
    return LedgerSheet(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(
            eyebrow: 'Tekrarlayan etki',
            title: 'Aylık düzenli akış',
            trailing: StatusPill(
              label:
                  'Net ${TlFormat.moneyFromKurus((income - expense).round())}',
              color: income - expense >= 0 ? palette.savings : palette.warning,
            ),
          ),
          const SizedBox(height: 8),
          ...sorted.take(4).map((subscription) {
            final value = double.tryParse(subscription.monthlyEquivalent) ?? 0;
            final color = subscription.isIncome
                ? palette.savings
                : palette.accent;
            return Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          subscription.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: palette.foreground),
                        ),
                      ),
                      Text(
                        '${TlFormat.money(subscription.monthlyEquivalent)} / ay',
                        style: Theme.of(context).textTheme.labelSmall
                            ?.copyWith(color: color),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  ProgressTrack(
                    value: maxValue <= 0 ? 0 : value / maxValue,
                    color: color,
                    height: 5,
                  ),
                ],
              ),
            );
          }),
          if (sorted.length > 4)
            Text(
              '+${sorted.length - 4} tekrarlayan kayıt daha',
              style: Theme.of(context).textTheme.labelSmall,
            ),
        ],
      ),
    );
  }
}

class _SpendingCard extends StatelessWidget {
  const _SpendingCard({required this.summary});

  final TransactionSummary summary;

  @override
  Widget build(BuildContext context) {
    final slices = summary.categoryTotals
        .map(
          (total) => ChartSlice(
            label: total.categoryName,
            value: double.tryParse(total.amount) ?? 0,
            formatted: TlFormat.money(total.amount),
          ),
        )
        .where((slice) => slice.value > 0)
        .toList();
    return LedgerSheet(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionHeader(
            eyebrow: 'Kategori dağılımı',
            title: 'Bu ay nereye harcadın?',
          ),
          const SizedBox(height: 6),
          DonutChart(
            slices: slices,
            centerLabel: 'Bu ay gider',
            centerValue: TlFormat.money(summary.expense),
          ),
        ],
      ),
    );
  }
}

class _BenchmarksCard extends StatelessWidget {
  const _BenchmarksCard({required this.summary});

  final TransactionSummary summary;

  static const _reference = <String, double>{
    'Market': 4500,
    'Fatura': 2200,
    'Ulaşım': 1800,
    'Eğitim': 1500,
    'Okul': 1500,
    'Harçlık': 900,
    'Yemek': 1600,
    'Akaryakıt': 1700,
    'Telekom': 600,
    'Ev': 3000,
    'Eğlence': 700,
  };

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final rows = <(String, double, double)>[];
    for (final total in summary.categoryTotals) {
      final reference = _reference[total.categoryName];
      if (reference == null) continue;
      final actual = double.tryParse(total.amount) ?? 0;
      rows.add((total.categoryName, actual, reference));
    }
    rows.sort((a, b) => (b.$2 - b.$3).abs().compareTo((a.$2 - a.$3).abs()));
    final visible = rows.take(4).toList();
    if (visible.isEmpty) return const SizedBox.shrink();
    return LedgerSheet(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionHeader(
            eyebrow: 'Yaklaşık benchmark',
            title: 'Benzer ailelerle kıyas',
          ),
          const SizedBox(height: 10),
          ...visible.map((row) {
            final delta = row.$3 == 0 ? 0.0 : (row.$2 - row.$3) / row.$3 * 100;
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          row.$1,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: palette.foreground),
                        ),
                      ),
                      Text(
                        '${TlFormat.percentFromNumber(delta)} (${TlFormat.moneyFromKurus(row.$2.round())})',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: delta > 0 ? palette.warning : palette.savings,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  ComparisonBars(
                    leftLabel: 'Sen',
                    leftValue: row.$2,
                    rightLabel: 'Ortalama',
                    rightValue: row.$3,
                  ),
                ],
              ),
            );
          }),
          Text(
            'Bu değerler yaklaşık ev bütçesi referanslarıdır; gerçek tüketici paneli verisi değildir.',
            style: Theme.of(context).textTheme.labelSmall
                ?.copyWith(color: palette.mutedForeground, fontSize: 9.5),
          ),
        ],
      ),
    );
  }
}

class _ShareCardButton extends StatelessWidget {
  const _ShareCardButton({required this.summary});

  final TransactionSummary summary;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return LedgerSheet(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionHeader(eyebrow: 'Paylaş', title: 'Aylık özet kartı'),
          const SizedBox(height: 6),
          Text(
            'Bu ayın gelir, gider ve kategori özetini tek mesajda paylaş.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _copy(context),
                  icon: const Icon(Icons.copy_all_outlined, size: 16),
                  label: const Text('Metni kopyala'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => _share(context),
                  icon: const Icon(Icons.ios_share, size: 16),
                  label: const Text('Paylaş'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Tasarruf oranı: ${_savingRate()}',
            style: Theme.of(context).textTheme.labelSmall
                ?.copyWith(color: palette.mutedForeground),
          ),
        ],
      ),
    );
  }

  String _savingRate() {
    final income = double.tryParse(summary.income) ?? 0;
    final expense = double.tryParse(summary.expense) ?? 0;
    if (income <= 0) return 'gelir verisi yok';
    final rate = ((income - expense) / income * 100)
        .clamp(-999, 999)
        .toDouble();
    return TlFormat.percentFromNumber(rate);
  }

  String _text() {
    final top = summary.categoryTotals.take(3).toList();
    final buffer = StringBuffer()
      ..writeln(
        'Cüzdan Koçu — ${TlFormat.monthYear(TlFormat.nowIstanbul())} özeti',
      )
      ..writeln('Gelir: ${TlFormat.money(summary.income)}')
      ..writeln('Gider: ${TlFormat.money(summary.expense)}')
      ..writeln('Net: ${TlFormat.money(summary.balance)}')
      ..writeln('Tasarruf oranı: ${_savingRate()}');
    if (top.isNotEmpty) {
      buffer.writeln('En yüksek kategoriler:');
      for (final total in top) {
        buffer.writeln(
          '• ${total.categoryName}: ${TlFormat.money(total.amount)}',
        );
      }
    }
    buffer.write('Cüzdan Koçu ile hazırlandı.');
    return buffer.toString();
  }

  Future<void> _copy(BuildContext context) async {
    await Clipboard.setData(ClipboardData(text: _text()));
    if (!context.mounted) return;
    showAppSnack(context, 'Özet metni panoya kopyalandı.');
  }

  Future<void> _share(BuildContext context) async {
    try {
      await SharePlus.instance.share(
        ShareParams(text: _text(), subject: 'Cüzdan Koçu aylık özeti'),
      );
    } catch (_) {
      if (!context.mounted) return;
      await _copy(context);
    }
  }
}

class _RecentTransactions extends StatelessWidget {
  const _RecentTransactions({
    required this.transactions,
    required this.categoryName,
    required this.onOpenTransactions,
  });

  final List<Transaction> transactions;
  final String Function(String?) categoryName;
  final void Function({String? mode}) onOpenTransactions;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final visible = transactions.take(5).toList();
    return LedgerSheet(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(
            eyebrow: 'Defter',
            title: 'Son işlemler',
            trailing: TextButton(
              onPressed: () => onOpenTransactions(),
              child: Text(
                transactions.length > 5
                    ? 'Tümü +${transactions.length - 5}'
                    : 'Tümü',
              ),
            ),
          ),
          const SizedBox(height: 6),
          if (visible.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Text(
                'Henüz işlem yok. İlk kaydını ekleyerek başla.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            )
          else
            ...visible.map((transaction) {
              final color = transaction.isIncome
                  ? palette.savings
                  : palette.accent;
              return InkWell(
                onTap: () => onOpenTransactions(),
                borderRadius: BorderRadius.circular(10),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  child: Row(
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          transaction.isIncome
                              ? Icons.south_west
                              : Icons.north_east,
                          size: 16,
                          color: color,
                        ),
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              transaction.displayMerchant,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.titleSmall,
                            ),
                            Text(
                              '${categoryName(transaction.categoryId)} · '
                              '${TlFormat.date(transaction.occurredAt)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.labelSmall,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        TlFormat.transactionAmount(
                          transaction.amount,
                          transaction.type,
                        ),
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: transaction.isIncome
                              ? palette.savings
                              : palette.foreground,
                          fontSize: 12.5,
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

class _KidBadges extends StatelessWidget {
  const _KidBadges({
    required this.transactions,
    required this.summary,
    required this.goals,
    required this.startedLessons,
  });

  final List<Transaction> transactions;
  final TransactionSummary? summary;
  final List<SavingGoal> goals;
  final int startedLessons;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final hasReceipt = transactions.any((t) => t.isReceipt);
    final hasGoalProgress = goals.any(
      (g) => g.isCompleted || g.progressRatio >= 0.5,
    );
    final hasAccumulation = goals.any(
      (g) => g.isAccumulation && (double.tryParse(g.currentAmount) ?? 0) > 0,
    );
    final income = double.tryParse(summary?.income ?? '0') ?? 0;
    final expense = double.tryParse(summary?.expense ?? '0') ?? 0;
    final badges = <(String, IconData, bool)>[
      ('İlk hareket', Icons.flag_outlined, transactions.isNotEmpty),
      ('Fiş kahramanı', Icons.receipt_long_outlined, hasReceipt),
      ('Bütçe denetçisi', Icons.balance_outlined, income > expense),
      ('Hedef bekçisi', Icons.emoji_events_outlined, hasGoalProgress),
      ('Kumbara dolduran', Icons.savings_outlined, hasAccumulation),
      ('Ders meraklısı', Icons.menu_book_outlined, startedLessons > 0),
    ];
    final unlocked = badges.where((b) => b.$3).length;
    return LedgerSheet(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(
            eyebrow: 'Rozetler',
            title: 'Küçük başarılar',
            trailing: StatusPill(
              label: '$unlocked/${badges.length}',
              color: palette.accent,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: badges.map((badge) {
              final active = badge.$3;
              return Container(
                width: 96,
                padding: const EdgeInsets.symmetric(
                  vertical: 10,
                  horizontal: 6,
                ),
                decoration: BoxDecoration(
                  color: active
                      ? palette.accent.withValues(alpha: 0.14)
                      : palette.muted.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: active ? palette.accent : palette.border,
                  ),
                ),
                child: Column(
                  children: [
                    Icon(
                      active ? badge.$2 : Icons.lock_outline,
                      size: 22,
                      color: active ? palette.accent : palette.mutedForeground,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      badge.$1,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: active
                            ? palette.foreground
                            : palette.mutedForeground,
                        fontSize: 9.5,
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}

class _KidCoachCard extends StatelessWidget {
  const _KidCoachCard({required this.onOpenChat});

  final VoidCallback onOpenChat;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return ReceiptTape(
      padding: const EdgeInsets.fromLTRB(14, 20, 14, 20),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: palette.secondary,
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.auto_awesome,
              color: palette.secondaryForeground,
              size: 22,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Koçun mini önerisi',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                Text(
                  'Harçlığının bir kısmını kumbaraya ayırmayı deneyelim mi?',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Koçla sohbet et',
            onPressed: onOpenChat,
            icon: const Icon(Icons.arrow_forward),
          ),
        ],
      ),
    );
  }
}

class OnboardingTourDialog extends StatefulWidget {
  const OnboardingTourDialog({super.key});

  @override
  State<OnboardingTourDialog> createState() => _OnboardingTourDialogState();
}

class _OnboardingTourDialogState extends State<OnboardingTourDialog> {
  final _controller = PageController();
  int _page = 0;

  static const _steps = <(String, String, IconData)>[
    (
      'Hoş geldin',
      'Cüzdan Koçu aile bütçeni tek defterte toplar. Kısa turla keşfet.',
      Icons.waving_hand_outlined,
    ),
    (
      '1. İşlemler',
      'Manuel gelir/gider ekle, fiş tara, tekrarlayan kayıtları yönet.',
      Icons.credit_card_outlined,
    ),
    (
      '2. Koç sohbeti',
      'Harcamalarını sor, kavramları öğren, grafiklerle gör.',
      Icons.chat_bubble_outline,
    ),
    (
      '3. Hedefler ve zarflar',
      'Birikim/tasarruf hedefi aç; aylık zarf limitlerini belirle.',
      Icons.track_changes,
    ),
    (
      '4. Dersler',
      'Finans Okulu’nda seviyene göre kısa dersler başlat.',
      Icons.menu_book_outlined,
    ),
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final isLast = _page == _steps.length - 1;
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 20),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: 230,
              child: PageView.builder(
                controller: _controller,
                itemCount: _steps.length,
                onPageChanged: (index) => setState(() => _page = index),
                itemBuilder: (context, index) {
                  final step = _steps[index];
                  return Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 64,
                        height: 64,
                        decoration: BoxDecoration(
                          color: palette.secondary,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          step.$3,
                          size: 30,
                          color: palette.secondaryForeground,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        step.$1,
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        step.$2,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  );
                },
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(
                _steps.length,
                (index) => Container(
                  width: index == _page ? 18 : 6,
                  height: 6,
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  decoration: BoxDecoration(
                    color: index == _page ? palette.primary : palette.border,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(_page == 0 ? 'Şimdi atla' : 'Kapat'),
                ),
                const Spacer(),
                FilledButton(
                  onPressed: () {
                    if (isLast) {
                      Navigator.of(context).pop();
                    } else {
                      _controller.nextPage(
                        duration: const Duration(milliseconds: 260),
                        curve: Curves.easeOut,
                      );
                    }
                  },
                  child: Text(isLast ? 'Turu bitir' : 'Sonraki'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
