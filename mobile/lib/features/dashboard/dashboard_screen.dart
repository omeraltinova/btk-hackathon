import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/format/datetime_tr.dart';
import '../../core/format/money.dart';
import '../../core/models/models.dart';
import '../../core/network/api_client.dart';
import '../../state/app_state.dart';
import '../../theme/ledger_surfaces.dart';
import '../../theme/ledger_tokens.dart';
import '../../widgets/charts/flow_bars_card.dart';
import '../../widgets/charts/spending_donut_chart.dart';
import '../../widgets/common/benchmarks_card.dart';
import '../../widgets/common/empty_dashboard_hero.dart';
import '../../widgets/common/kid_badges_shelf.dart';
import '../../widgets/common/monthly_summary_share_sheet.dart';
import '../../widgets/common/onboarding_tour_dialog.dart';
import '../../widgets/common/transaction_edit_sheet.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  TransactionSummary? _summary;
  List<AppTransaction> _transactions = const [];
  List<Category> _categories = const [];
  List<SavingGoal> _goals = const [];
  List<Subscription> _subscriptions = const [];
  bool _loading = true;
  String? _error;
  int _lastRevision = -1;
  bool _tourChecked = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final appState = context.watch<AppState>();
    if (_lastRevision != appState.dataRevision) {
      _lastRevision = appState.dataRevision;
      unawaited(_loadAll());
    }
  }

  Future<void> _loadAll({bool materialize = true}) async {
    final appState = context.read<AppState>();
    if (!appState.isAuthenticated) return;

    if (_summary == null && mounted) {
      setState(() => _loading = true);
    }

    try {
      if (materialize) {
        try {
          await appState.api.post<Object?>(
            '/api/recurring/materialize',
            (json) => json,
            body: <String, dynamic>{},
          );
        } catch (_) {
          // Best-effort materialization; dashboard still loads if offline or no recurring items.
        }
      }

      final results = await Future.wait<Object?>([
        appState.api.get<TransactionSummary>(
          '/api/transactions/summary',
          (json) => TransactionSummary.fromJson(Map<String, dynamic>.from(json as Map)),
        ),
        appState.api.get<List<AppTransaction>>(
          '/api/transactions?limit=50',
          (json) => (json as List)
              .map((e) => AppTransaction.fromJson(Map<String, dynamic>.from(e as Map)))
              .toList(),
        ),
        appState.api.get<List<Category>>(
          '/api/categories',
          (json) => (json as List)
              .map((e) => Category.fromJson(Map<String, dynamic>.from(e as Map)))
              .toList(),
        ),
        appState.api.get<List<SavingGoal>>(
          '/api/saving-goals',
          (json) => (json as List)
              .map((e) => SavingGoal.fromJson(Map<String, dynamic>.from(e as Map)))
              .toList(),
        ),
        appState.api.get<List<Subscription>>(
          '/api/subscriptions',
          (json) => (json as List)
              .map((e) => Subscription.fromJson(Map<String, dynamic>.from(e as Map)))
              .toList(),
        ),
      ]);

      if (!mounted) return;
      setState(() {
        _summary = results[0] as TransactionSummary;
        _transactions = results[1] as List<AppTransaction>;
        _categories = results[2] as List<Category>;
        _goals = results[3] as List<SavingGoal>;
        _subscriptions = results[4] as List<Subscription>;
        _loading = false;
        _error = null;
      });

      if (!_tourChecked) {
        _tourChecked = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          unawaited(
            showOnboardingTourIfNeeded(
              context,
              store: appState.store,
              disabled: appState.isKidMode,
              onNavigate: (route) => appState.navigateTo(route),
            ),
          );
        });
      }
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _error = err is ApiError ? err.detail : 'Özet yüklenemedi, tekrar dener misin?';
        _loading = false;
      });
    }
  }

  Future<void> _deleteTransaction(AppTransaction tx) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Kaydı sil?'),
        content: Text(
          '${tx.merchant ?? tx.description ?? 'Bu kayıt'} (${formatKurus(amountToKurus(tx.amount))}) kalıcı olarak silinsin mi?',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Sil')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final appState = context.read<AppState>();
    try {
      await appState.api.delete('/api/transactions/${tx.id}');
      appState.notifyDataChanged();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Kayıt silindi.')),
        );
      }
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(err is ApiError ? err.detail : 'Kayıt silinemedi.')),
        );
      }
    }
  }

  String _categoryNameFor(String? id) {
    if (id == null) return 'Kategorisiz';
    for (final c in _categories) {
      if (c.id == id) return c.name;
    }
    return 'Kategori';
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final isKid = appState.isKidMode;
    final palette = context.ledger;

    if (_loading && _summary == null) {
      return const Center(child: CircularProgressIndicator());
    }

    final summary = _summary;
    final incomeKurus = amountToKurus(summary?.income ?? '0');
    final expenseKurus = amountToKurus(summary?.expense ?? '0');
    final balanceKurus = amountToKurus(summary?.balance ?? '0');
    final remainingBudgetKurus = amountToKurus(summary?.remainingBudget ?? '0');
    final activeEnvelopes = (summary?.envelopes ?? const <BudgetEnvelope>[])
        .where((e) => amountToKurus(e.budget) > 0)
        .toList();
    final activeGoals = _goals.where((g) => g.status == 'active').toList();

    return RefreshIndicator(
      onRefresh: () async {
        await appState.loadInsights();
        await _loadAll();
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
        children: [
          if (_error != null) ...[
            ErrorBanner(message: _error!, onDismiss: () => setState(() => _error = null)),
            const SizedBox(height: 12),
          ],
          if (appState.activeInsights.isNotEmpty) ...[
            _InlineInsightStrip(
              insight: appState.activeInsights.first,
              onOpenChat: () => appState.openChatWithPrompt(
                PendingChatHandoff(
                  message: 'Şu koç uyarısını açıkla: ${appState.activeInsights.first.title} — ${appState.activeInsights.first.content}',
                  source: 'panel',
                  title: appState.activeInsights.first.title,
                ),
              ),
              onDismiss: () {
                final id = appState.activeInsights.first.id;
                final messenger = ScaffoldMessenger.of(context);
                appState.dismissInsightWithUndo(
                  id,
                  showUndoToast: (undo) {
                    messenger.hideCurrentSnackBar();
                    messenger.showSnackBar(
                      SnackBar(
                        duration: const Duration(seconds: 5),
                        content: const Text('Uyarı kapatıldı.'),
                        action: SnackBarAction(label: 'Geri al', onPressed: undo),
                      ),
                    );
                  },
                  showErrorToast: (err) => messenger.showSnackBar(SnackBar(content: Text(err))),
                );
              },
            ),
            const SizedBox(height: 12),
          ],
          _DashboardHeroCard(
            isKid: isKid,
            userName: appState.activeUser?.name ?? '',
            periodStart: summary?.periodStart,
            incomeKurus: incomeKurus,
            expenseKurus: expenseKurus,
            balanceKurus: balanceKurus,
            remainingBudgetKurus: remainingBudgetKurus,
            hasBudget: amountToKurus(summary?.budgetedMonth ?? '0') > 0,
            onAddTransaction: () => appState.navigateTo(AppRoute.transactions),
            onAskCoach: () => appState.navigateTo(AppRoute.chat),
            onOpenGoals: () => appState.navigateTo(AppRoute.goals),
          ),
          const SizedBox(height: 14),
          if (_transactions.isEmpty) ...[
            EmptyDashboardHero(
              isKid: isKid,
              onScanReceipt: () => appState.navigateTo(AppRoute.transactions),
              onAddTransaction: () => appState.navigateTo(AppRoute.transactions),
              onOpenChat: () => appState.navigateTo(AppRoute.chat),
            ),
            const SizedBox(height: 14),
          ],
          if (isKid) ...[
            KidBadgesShelf(
              transactions: _transactions,
              goals: _goals,
              incomeKurus: incomeKurus,
              expenseKurus: expenseKurus,
            ),
            const SizedBox(height: 14),
          ],
          if (!isKid && activeEnvelopes.isNotEmpty) ...[
            _EnvelopesRailCard(
              envelopes: activeEnvelopes,
              onOpenEnvelopes: () => appState.navigateTo(AppRoute.goals, envelopesTab: true),
            ),
            const SizedBox(height: 14),
          ],
          if (activeGoals.isNotEmpty || isKid) ...[
            _GoalsPreviewCard(
              goals: activeGoals,
              isKid: isKid,
              onOpenGoals: () => appState.navigateTo(AppRoute.goals),
            ),
            const SizedBox(height: 14),
          ],
          if (!isKid) ...[
            MonthEndProjectionCard(summary: summary),
            const SizedBox(height: 14),
            MonthlySummaryShareCard(summary: summary),
            const SizedBox(height: 14),
            FlowBarsCard(summary: summary),
            const SizedBox(height: 14),
            _RecurringImpactCard(
              subscriptions: _subscriptions,
              onOpenTransactions: () => appState.navigateTo(AppRoute.transactions),
            ),
            const SizedBox(height: 14),
          ],
          SpendingDonutChart(
            totals: summary?.categoryTotals ?? const [],
            title: isKid ? 'Harcamaların dağılımı' : 'Kategori dağılımı',
            eyebrow: isKid ? 'Nereye gitti?' : 'Harcama kırılımı',
          ),
          const SizedBox(height: 14),
          if (!isKid && (summary?.categoryTotals.isNotEmpty ?? false)) ...[
            BenchmarksCard(categoryTotals: summary!.categoryTotals),
            const SizedBox(height: 14),
          ],
          LedgerSheet(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Eyebrow('Son defter kayıtları'),
                          const SizedBox(height: 4),
                          Text(
                            isKid ? 'Son harcamalarım' : 'Son işlemler',
                            style: context.displayStyle(size: 20),
                          ),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: () => appState.navigateTo(AppRoute.transactions),
                      child: const Text('Tümü'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (_transactions.isEmpty)
                  Text(
                    'Henüz kayıt yok. İşlemler sekmesinden ilk kaydı ekleyebilirsin.',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(color: palette.mutedForeground),
                  )
                else
                  for (final tx in _transactions.take(5)) ...[
                    _DashboardTxTile(
                      tx: tx,
                      categoryName: _categoryNameFor(tx.categoryId),
                      onEdit: () async {
                        final updated = await showTransactionEditSheet(
                          context,
                          api: appState.api,
                          transaction: tx,
                          categories: _categories,
                        );
                        if (updated != null) {
                          appState.notifyDataChanged();
                        }
                      },
                      onDelete: () => _deleteTransaction(tx),
                    ),
                    const SizedBox(height: 8),
                  ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _InlineInsightStrip extends StatelessWidget {
  const _InlineInsightStrip({
    required this.insight,
    required this.onOpenChat,
    required this.onDismiss,
  });

  final ProactiveInsight insight;
  final VoidCallback onOpenChat;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final palette = context.ledger;
    final tint = insight.severity == 'critical'
        ? palette.destructive
        : (insight.severity == 'warning' ? palette.accent : palette.primary);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: tint.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: tint.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.tips_and_updates_outlined, size: 18, color: tint == palette.accent ? palette.onAccent : tint),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  insight.title,
                  style: context.displayStyle(size: 16),
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: onDismiss,
                icon: const Icon(Icons.close_rounded, size: 18),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            insight.content,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: palette.mutedForeground),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: onOpenChat,
              icon: const Icon(Icons.forum_outlined, size: 16),
              label: Text(insight.actionLabel ?? 'Koça sor'),
            ),
          ),
        ],
      ),
    );
  }
}

class _DashboardHeroCard extends StatelessWidget {
  const _DashboardHeroCard({
    required this.isKid,
    required this.userName,
    required this.periodStart,
    required this.incomeKurus,
    required this.expenseKurus,
    required this.balanceKurus,
    required this.remainingBudgetKurus,
    required this.hasBudget,
    required this.onAddTransaction,
    required this.onAskCoach,
    required this.onOpenGoals,
  });

  final bool isKid;
  final String userName;
  final String? periodStart;
  final int incomeKurus;
  final int expenseKurus;
  final int balanceKurus;
  final int remainingBudgetKurus;
  final bool hasBudget;
  final VoidCallback onAddTransaction;
  final VoidCallback onAskCoach;
  final VoidCallback onOpenGoals;

  @override
  Widget build(BuildContext context) {
    final palette = context.ledger;
    final periodLabel = periodStart != null
        ? formatMonthYearFromStringTR(periodStart)
        : formatMonthYearTR(istanbulNow());

    return LedgerSheet(
      showBinderHoles: true,
      accentShadow: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Eyebrow(
                  isKid ? 'Kumbara Özeti · $periodLabel' : 'Aylık Defter · $periodLabel',
                ),
              ),
              StampLabel(text: isKid ? 'Çocuk Modu' : 'Bu Ay'),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            isKid
                ? (userName.isNotEmpty ? 'Selam $userName, kumbaran ne durumda?' : 'Kumbaran ne durumda?')
                : 'Net durum',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: palette.mutedForeground,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              formatKurus(balanceKurus),
              style: context.displayStyle(
                size: 36,
                color: balanceKurus >= 0 ? palette.primary : palette.destructive,
              ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _MiniStatBox(
                  label: isKid ? 'Harçlık / Gelir' : 'Bu ay gelir',
                  value: formatKurus(incomeKurus),
                  accent: palette.primary,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _MiniStatBox(
                  label: isKid ? 'Harcadım' : 'Bu ay gider',
                  value: formatKurus(expenseKurus),
                  accent: palette.accent,
                ),
              ),
            ],
          ),
          if (!isKid && hasBudget) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: palette.secondary.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  Icon(Icons.account_balance_wallet_outlined, size: 17, color: palette.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Kalan zarf bütçesi',
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                  Text(
                    formatKurus(remainingBudgetKurus),
                    style: context.displayStyle(size: 16).copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                onPressed: onAddTransaction,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: Text(isKid ? 'Harçlık / gider ekle' : 'İşlem & fiş ekle'),
              ),
              FilledButton.tonalIcon(
                onPressed: onAskCoach,
                icon: const Icon(Icons.forum_outlined, size: 17),
                label: const Text('Koça sor'),
              ),
              OutlinedButton.icon(
                onPressed: onOpenGoals,
                icon: const Icon(Icons.track_changes_rounded, size: 17),
                label: const Text('Hedefler'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MiniStatBox extends StatelessWidget {
  const _MiniStatBox({
    required this.label,
    required this.value,
    required this.accent,
  });

  final String label;
  final String value;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final palette = context.ledger;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: palette.background.withValues(alpha: 0.78),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.border.withValues(alpha: 0.65)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(width: 8, height: 8, decoration: BoxDecoration(color: accent, shape: BoxShape.circle)),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(color: palette.mutedForeground),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: context.displayStyle(size: 18).copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EnvelopesRailCard extends StatelessWidget {
  const _EnvelopesRailCard({
    required this.envelopes,
    required this.onOpenEnvelopes,
  });

  final List<BudgetEnvelope> envelopes;
  final VoidCallback onOpenEnvelopes;

  @override
  Widget build(BuildContext context) {
    final palette = context.ledger;
    return LedgerSheet(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(child: Eyebrow('Nakit zarflar')),
              TextButton(
                onPressed: onOpenEnvelopes,
                child: const Text('Zarfları yönet'),
              ),
            ],
          ),
          Text('Aylık bütçe zarfları', style: context.displayStyle(size: 20)),
          const SizedBox(height: 12),
          SizedBox(
            height: 136,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: envelopes.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (context, index) {
                final env = envelopes[index];
                final budget = amountToKurus(env.budget);
                final spent = amountToKurus(env.spent);
                final frac = budget > 0 ? (spent / budget).clamp(0.0, 1.0) : 0.0;
                final barColor = env.isSavingsGoal
                    ? palette.primary
                    : env.status == 'over'
                        ? palette.destructive
                        : env.status == 'watch'
                            ? palette.accent
                            : palette.primary;
                return SizedBox(
                  width: 215,
                  child: InkWell(
                    onTap: onOpenEnvelopes,
                    borderRadius: BorderRadius.circular(20),
                    child: CashEnvelope(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            env.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.displayStyle(size: 16),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Harcanan ${formatKurus(spent)} / ${formatKurus(budget)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.labelSmall?.copyWith(color: palette.mutedForeground),
                          ),
                          const Spacer(),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(999),
                            child: LinearProgressIndicator(
                              value: frac,
                              minHeight: 7,
                              backgroundColor: palette.muted.withValues(alpha: 0.45),
                              valueColor: AlwaysStoppedAnimation<Color>(barColor),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Kalan: ${formatKurus(amountToKurus(env.remaining))}',
                            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: env.status == 'over' ? palette.destructive : palette.foreground,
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
      ),
    );
  }
}

class _GoalsPreviewCard extends StatelessWidget {
  const _GoalsPreviewCard({
    required this.goals,
    required this.isKid,
    required this.onOpenGoals,
  });

  final List<SavingGoal> goals;
  final bool isKid;
  final VoidCallback onOpenGoals;

  @override
  Widget build(BuildContext context) {
    final palette = context.ledger;
    return LedgerSheet(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Eyebrow(isKid ? 'Birikim kumbaran' : 'Aktif hedefler')),
              TextButton(onPressed: onOpenGoals, child: const Text('Hedeflere git')),
            ],
          ),
          Text(isKid ? 'Hedeflerin' : 'Birikim ve tasarruf hedefleri', style: context.displayStyle(size: 20)),
          const SizedBox(height: 10),
          if (goals.isEmpty)
            Text(
              'Henüz aktif hedefin yok. Hedefler sekmesinden hazır şablonlarla 10 saniyede ekleyebilirsin.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: palette.mutedForeground),
            )
          else
            for (final goal in goals.take(3)) ...[
              Builder(
                builder: (context) {
                  final target = goal.goalType == 'accumulation'
                      ? amountToKurus(goal.targetAmount ?? '0')
                      : amountToKurus(goal.targetSavingAmount);
                  final current = amountToKurus(goal.currentAmount);
                  final pct = target > 0 ? (current / target).clamp(0.0, 1.0) : 0.0;
                  return InkWell(
                    onTap: onOpenGoals,
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: palette.background.withValues(alpha: 0.72),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: palette.border.withValues(alpha: 0.6)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  goal.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w800),
                                ),
                              ),
                              Text(
                                '${(pct * 100).round()}%',
                                style: context.displayStyle(size: 14, color: palette.primary),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(999),
                            child: LinearProgressIndicator(
                              value: pct,
                              minHeight: 7,
                              backgroundColor: palette.muted.withValues(alpha: 0.45),
                              valueColor: AlwaysStoppedAnimation<Color>(palette.primary),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${formatKurus(current)} / ${formatKurus(target)}',
                            style: Theme.of(context).textTheme.labelSmall?.copyWith(color: palette.mutedForeground),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ],
        ],
      ),
    );
  }
}

class _RecurringImpactCard extends StatelessWidget {
  const _RecurringImpactCard({
    required this.subscriptions,
    required this.onOpenTransactions,
  });

  final List<Subscription> subscriptions;
  final VoidCallback onOpenTransactions;

  @override
  Widget build(BuildContext context) {
    final palette = context.ledger;
    final active = subscriptions.where((s) => s.isActive).toList();
    if (active.isEmpty) return const SizedBox.shrink();

    final maxAmount = active.fold<int>(1, (m, s) {
      final est = amountToKurus(s.amount);
      return est > m ? est : m;
    });

    return LedgerSheet(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(child: Eyebrow('Düzenli akış')),
              TextButton(onPressed: onOpenTransactions, child: const Text('Yönet')),
            ],
          ),
          Text('Aktif tekrarlayan kayıtlar', style: context.displayStyle(size: 20)),
          const SizedBox(height: 12),
          for (final sub in active.take(4)) ...[
            Builder(
              builder: (context) {
                final kurus = amountToKurus(sub.amount);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${sub.name} · ${sub.recurrenceLabel}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w800),
                            ),
                          ),
                          Text(
                            formatKurus(kurus),
                            style: context.displayStyle(
                              size: 14,
                              color: sub.type == 'income' ? palette.primary : palette.foreground,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: LinearProgressIndicator(
                          value: (kurus / maxAmount).clamp(0.0, 1.0),
                          minHeight: 7,
                          backgroundColor: palette.muted.withValues(alpha: 0.45),
                          valueColor: AlwaysStoppedAnimation<Color>(
                            sub.type == 'income' ? palette.primary : palette.accent,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ],
      ),
    );
  }
}

class _DashboardTxTile extends StatelessWidget {
  const _DashboardTxTile({
    required this.tx,
    required this.categoryName,
    required this.onEdit,
    required this.onDelete,
  });

  final AppTransaction tx;
  final String categoryName;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final palette = context.ledger;
    final isIncome = tx.type == 'income';

    return InkWell(
      onTap: onEdit,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: palette.background.withValues(alpha: 0.72),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: palette.border.withValues(alpha: 0.6)),
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: (isIncome ? palette.primary : palette.accent).withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                isIncome ? Icons.north_east_rounded : Icons.south_west_rounded,
                size: 18,
                color: isIncome ? palette.primary : palette.onAccent,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tx.merchant ?? tx.description ?? categoryName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  Text(
                    '$categoryName · ${formatDateTR(tx.occurredAt)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(color: palette.mutedForeground),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '${isIncome ? '+' : '-'}${formatKurus(amountToKurus(tx.amount))}',
              style: context.displayStyle(
                size: 15,
                color: isIncome ? palette.primary : palette.foreground,
              ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              tooltip: 'Sil',
              onPressed: onDelete,
              icon: Icon(Icons.delete_outline_rounded, size: 18, color: palette.mutedForeground),
            ),
          ],
        ),
      ),
    );
  }
}
