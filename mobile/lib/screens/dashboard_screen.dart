import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/api_client.dart';
import '../core/formatters.dart';
import '../core/recurring_analysis.dart';
import '../core/theme.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../widgets/ledger_widgets.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  bool _isRefreshingInsight = false;

  Future<void> _handleRefreshInsight() async {
    final appState = AppStateScope.of(context);
    setState(() => _isRefreshingInsight = true);
    try {
      await appState.refreshInsights();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Koç içgörüleri güncellendi.')),
        );
      }
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              err is ApiError ? err.detail : 'İçgörü yenilenemedi.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isRefreshingInsight = false);
    }
  }

  void _openMonthlyShareDialog({
    required String monthLabel,
    required int incomeKurus,
    required int expenseKurus,
    required int netKurus,
    required List<MapEntry<String, int>> topCategories,
    required int activeGoalCount,
  }) {
    final savingsRate = incomeKurus > 0
        ? (((incomeKurus - expenseKurus) / incomeKurus) * 100).round()
        : 0;
    final topCatSummary = topCategories.isEmpty
        ? 'Henüz gider kaydı yok'
        : topCategories
            .take(3)
            .map((e) => '${e.key} (${formatKurus(e.value)})')
            .join(', ');

    final shareText = '''
📒 Cüzdan Koçu — $monthLabel Özeti
• Toplam Gelir: ${formatKurus(incomeKurus)}
• Toplam Gider: ${formatKurus(expenseKurus)}
• Net Durum: ${formatKurus(netKurus)} (%$savingsRate tasarruf oranı)
• Öne Çıkan Kategoriler: $topCatSummary
• Aktif Hedef Sayısı: $activeGoalCount
'''.trim();

    showDialog<void>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: Text('$monthLabel Özet Kartı'),
          content: SingleChildScrollView(
            child: ReceiptTape(
              highlighted: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  const StampLabel(
                    text: 'Aile paylaşım özeti',
                    icon: Icons.share_outlined,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    shareText,
                    style: const TextStyle(
                      fontSize: 13,
                      height: 1.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Kapat'),
            ),
            ElevatedButton.icon(
              onPressed: () async {
                final messenger = ScaffoldMessenger.of(context);
                await Clipboard.setData(ClipboardData(text: shareText));
                if (ctx.mounted) {
                  Navigator.of(ctx).pop();
                  messenger.showSnackBar(
                    const SnackBar(
                      content: Text('Aylık özet panoya kopyalandı.'),
                    ),
                  );
                }
              },
              icon: const Icon(Icons.copy, size: 16),
              label: const Text('Özeti kopyala'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final appState = AppStateScope.of(context);
    final palette = LedgerPalette.of(context);
    final isKid = appState.isKid;
    final now = DateTime.now().toUtc().add(const Duration(hours: 3));
    final currentMonthYear = formatMonthYearTR(now);

    final thisMonthTxs = appState.transactions.where((tx) {
      final dt = toIstanbulDateTime(tx.occurredAt);
      return dt.year == now.year && dt.month == now.month;
    }).toList();

    final prevMonthDate = DateTime(now.year, now.month - 1, 1);
    final lastMonthTxs = appState.transactions.where((tx) {
      final dt = toIstanbulDateTime(tx.occurredAt);
      return dt.year == prevMonthDate.year && dt.month == prevMonthDate.month;
    }).toList();

    var thisMonthIncome = 0;
    var thisMonthExpense = 0;
    final categoryTotals = <String, int>{};

    for (final tx in thisMonthTxs) {
      final kurus = amountToKurus(tx.amount);
      if (tx.type == TransactionType.income) {
        thisMonthIncome += kurus;
      } else {
        thisMonthExpense += kurus;
        final catName = tx.categoryId != null
            ? (appState.categoryMap[tx.categoryId!]?.name ?? 'Genel')
            : 'Genel';
        categoryTotals[catName] = (categoryTotals[catName] ?? 0) + kurus;
      }
    }

    var lastMonthIncome = 0;
    var lastMonthExpense = 0;
    for (final tx in lastMonthTxs) {
      final kurus = amountToKurus(tx.amount);
      if (tx.type == TransactionType.income) {
        lastMonthIncome += kurus;
      } else {
        lastMonthExpense += kurus;
      }
    }

    final thisMonthNet = thisMonthIncome - thisMonthExpense;
    final lastMonthNet = lastMonthIncome - lastMonthExpense;

    final activeSubs =
        appState.subscriptions.where((sub) => sub.isActive).toList();
    var recurringExpenseMonthly = 0;
    var recurringIncomeMonthly = 0;
    for (final sub in activeSubs) {
      final eq = monthlyEquivalentKurus(sub);
      if (sub.type == TransactionType.income) {
        recurringIncomeMonthly += eq;
      } else {
        recurringExpenseMonthly += eq;
      }
    }

    final sortedCategories = categoryTotals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    if (isKid) {
      return _buildKidDashboard(
        context: context,
        appState: appState,
        palette: palette,
        thisMonthIncome: thisMonthIncome,
        thisMonthExpense: thisMonthExpense,
        thisMonthNet: thisMonthNet,
        sortedCategories: sortedCategories,
      );
    }

    final topInsight =
        appState.insights.isNotEmpty ? appState.insights.first : null;
    final isEmpty =
        appState.transactions.isEmpty && appState.subscriptions.isEmpty;

    return RefreshIndicator(
      onRefresh: appState.reloadAllData,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: <Widget>[
          // Hero Ledger Sheet
          LedgerSheet(
            showBinderHoles: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    const StampLabel(
                      text: 'Ev bütçesi defteri',
                      icon: Icons.menu_book_outlined,
                    ),
                    StampLabel(
                      text: currentMonthYear,
                      color: palette.mutedForeground,
                      tilted: false,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  'Hoş geldin, ${appState.effectiveUser?.name ?? 'Ev Bütçesi'}',
                  style: TextStyle(
                    color: palette.foreground,
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.6,
                    height: 1.12,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Bu ayın gelir, gider, zarf limitleri ve proaktif koç önerileri tek sayfada.',
                  style: TextStyle(
                    color: palette.mutedForeground,
                    fontSize: 13.5,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    ElevatedButton.icon(
                      onPressed: () => appState.navigateTo(
                        AppTab.transactions,
                        transactionMode: 'oneTime',
                      ),
                      icon: const Icon(Icons.add_circle_outline, size: 17),
                      label: const Text('Gelir / Gider ekle'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => appState.navigateTo(
                        AppTab.transactions,
                        transactionMode: 'receipt',
                      ),
                      icon: const Icon(Icons.camera_alt_outlined, size: 17),
                      label: const Text('Fiş tara'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _openMonthlyShareDialog(
                        monthLabel: currentMonthYear,
                        incomeKurus: thisMonthIncome,
                        expenseKurus: thisMonthExpense,
                        netKurus: thisMonthNet,
                        topCategories: sortedCategories,
                        activeGoalCount: appState.savingGoals
                            .where((g) => g.status == SavingGoalStatus.active)
                            .length,
                      ),
                      icon: const Icon(Icons.ios_share, size: 16),
                      label: const Text('Aylık özet kartı'),
                    ),
                  ],
                ),
              ],
            ),
          ),

          if (isEmpty) ...<Widget>[
            const SizedBox(height: 14),
            _EmptyDashboardHero(appState: appState),
          ],

          // Proactive Insight Banner
          const SizedBox(height: 14),
          _InsightBannerCard(
            insight: topInsight,
            isRefreshing: _isRefreshingInsight,
            onRefresh: _handleRefreshInsight,
            onDismiss: topInsight == null
                ? null
                : () {
                    appState.dismissInsightWithUndo(
                      topInsight,
                      onServerError: () {
                        if (!mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content:
                                Text('İçgörü kapatılamadı, tekrar dener misin?'),
                          ),
                        );
                      },
                    );
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: const Text('İçgörü kapatıldı.'),
                        action: SnackBarAction(
                          label: 'Geri al',
                          onPressed: () =>
                              appState.undoDismissInsight(topInsight),
                        ),
                      ),
                    );
                  },
            onAction: () {
              if (topInsight == null) return;
              if (topInsight.insightType == 'savings_opportunity' ||
                  topInsight.insightType.contains('goal')) {
                appState.navigateTo(AppTab.goals);
              } else if (topInsight.insightType == 'upcoming_recurring' ||
                  topInsight.insightType == 'receipt_activity') {
                appState.navigateTo(AppTab.transactions);
              } else {
                appState.handoffToCoach(
                  message:
                      '${topInsight.title}: ${topInsight.content} Bunun için somut bir bütçe ve tasarruf planı çıkarır mısın?',
                  source: 'insight',
                  title: topInsight.title,
                );
              }
            },
          ),

          // 5 CashEnvelope summary cards
          const SizedBox(height: 16),
          const SectionEyebrow('Ayın hızlı zarf özeti'),
          const SizedBox(height: 8),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.48,
            children: <Widget>[
              _MetricEnvelopeCard(
                label: 'Bu Ay Gelir',
                value: formatKurus(thisMonthIncome),
                subtitle: 'Düzenli: ${formatKurus(recurringIncomeMonthly)}',
                icon: Icons.trending_up,
                onTap: () => appState.navigateTo(AppTab.incomeExpense),
              ),
              _MetricEnvelopeCard(
                label: 'Bu Ay Gider',
                value: formatKurus(thisMonthExpense),
                subtitle: '${thisMonthTxs.where((t) => t.type == TransactionType.expense).length} gider kaydı',
                icon: Icons.trending_down,
                onTap: () => appState.navigateTo(AppTab.incomeExpense),
              ),
              _MetricEnvelopeCard(
                label: 'Net Bakiye',
                value: formatKurus(thisMonthNet),
                subtitle: thisMonthNet >= 0
                    ? 'Gelir giderden fazla'
                    : 'Gider geliri aştı',
                icon: Icons.account_balance_wallet_outlined,
                onTap: () => appState.navigateTo(AppTab.incomeExpense),
              ),
              _MetricEnvelopeCard(
                label: 'Aylık Tekrar Gider',
                value: formatKurus(recurringExpenseMonthly),
                subtitle:
                    '${activeSubs.where((s) => s.type == TransactionType.expense).length} aktif abonelik/fatura',
                icon: Icons.autorenew,
                onTap: () => appState.navigateTo(
                  AppTab.transactions,
                  transactionMode: 'recurring',
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          CashEnvelope(
            onTap: () => appState.navigateTo(
              AppTab.transactions,
              transactionMode: 'receipt',
            ),
            child: Row(
              children: <Widget>[
                Icon(Icons.receipt_long_outlined, color: palette.primary),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      const Text(
                        'Taranan Fiş Kayıtları',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13.5,
                        ),
                      ),
                      Text(
                        'Toplam ${appState.receipts.length} fiş · Yeni fiş okutmak için dokun',
                        style: TextStyle(
                          color: palette.mutedForeground,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right, size: 18),
              ],
            ),
          ),

          // Month-end projection band
          const SizedBox(height: 16),
          _MonthEndProjectionCard(
            now: now,
            thisMonthIncome: thisMonthIncome,
            thisMonthExpense: thisMonthExpense,
            recurringExpenseMonthly: recurringExpenseMonthly,
          ),

          // Envelope budget preview board
          if (appState.envelopeSummary != null) ...<Widget>[
            const SizedBox(height: 16),
            _EnvelopePreviewBoard(
              summary: appState.envelopeSummary!,
              onOpenEnvelopes: (slug) => appState.navigateTo(
                AppTab.envelopes,
                envelopeSlug: slug,
              ),
            ),
          ],

          // Active Goals rail
          const SizedBox(height: 16),
          _GoalsPreviewRail(
            goals: appState.savingGoals,
            onOpenGoals: (goalId) =>
                appState.navigateTo(AppTab.goals, goalId: goalId),
            onAskCoachPlan: () => appState.handoffToCoach(
              message:
                  'Son 30 günlük harcama ve aboneliklerime bakarak bana akıllı bir tasarruf ve birikim hedef planı çıkarır mısın?',
              source: 'dashboard-goals',
              title: 'Akıllı hedef planı',
            ),
          ),

          // This Month vs Last Month comparison
          const SizedBox(height: 16),
          _MonthComparisonCard(
            thisMonthIncome: thisMonthIncome,
            lastMonthIncome: lastMonthIncome,
            thisMonthExpense: thisMonthExpense,
            lastMonthExpense: lastMonthExpense,
            thisMonthNet: thisMonthNet,
            lastMonthNet: lastMonthNet,
          ),

          // Category Spending Donut Chart
          const SizedBox(height: 16),
          LedgerSheet(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        SectionEyebrow('Kategori dağılımı'),
                        SizedBox(height: 3),
                        Text(
                          'Bu ay nereye harcadık?',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                    TextButton(
                      onPressed: () =>
                          appState.navigateTo(AppTab.incomeExpense),
                      child: const Text('Detaya git'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                InteractiveDonutChart(
                  slices: List<DonutChartSlice>.generate(
                    sortedCategories.length,
                    (index) {
                      final entry = sortedCategories[index];
                      return DonutChartSlice(
                        label: entry.key,
                        value: entry.value.toDouble(),
                        formattedValue: formatKurus(entry.value),
                        color: palette.chartPalette[
                            index % palette.chartPalette.length],
                      );
                    },
                  ),
                  centerTitle: 'Toplam Gider',
                  centerValue: formatKurus(thisMonthExpense),
                ),
              ],
            ),
          ),

          // Benchmarks Card ("Benzer ailelere göre")
          if (appState.benchmarks != null &&
              appState.benchmarks!.items.isNotEmpty) ...<Widget>[
            const SizedBox(height: 16),
            _BenchmarksSectionCard(benchmarks: appState.benchmarks!),
          ],
        ],
      ),
    );
  }

  Widget _buildKidDashboard({
    required BuildContext context,
    required AppState appState,
    required LedgerPalette palette,
    required int thisMonthIncome,
    required int thisMonthExpense,
    required int thisMonthNet,
    required List<MapEntry<String, int>> sortedCategories,
  }) {
    final completedOrActiveGoals = appState.savingGoals.length;
    final hasAccumulationProgress = appState.savingGoals.any(
      (g) =>
          g.goalType == SavingGoalType.accumulation &&
          amountToKurus(g.currentAmount) > 0,
    );
    final hasEnvelopeWithinLimit = appState.envelopeSummary?.envelopes.any(
          (e) => e.status == EnvelopeStatus.good,
        ) ??
        false;

    final badges = <_KidBadgeItem>[
      _KidBadgeItem(
        title: 'İlk hareket',
        subtitle: 'Deftere ilk harçlık veya harcamanı yazdın',
        icon: Icons.stars_rounded,
        unlocked: appState.transactions.isNotEmpty,
      ),
      _KidBadgeItem(
        title: 'Fiş kahramanı',
        subtitle: 'En az bir alışveriş fişi tarattın',
        icon: Icons.camera_enhance_rounded,
        unlocked: appState.receipts.isNotEmpty ||
            appState.transactions
                .any((t) => t.source == TransactionSource.receipt),
      ),
      _KidBadgeItem(
        title: 'Bütçe denetçisi',
        subtitle: 'Harcamalarını zarf sınırları içinde tuttun',
        icon: Icons.shield_outlined,
        unlocked: hasEnvelopeWithinLimit || thisMonthNet >= 0,
      ),
      _KidBadgeItem(
        title: 'Hedef bekçisi',
        subtitle: 'Kendine bir kumbara veya tasarruf hedefi seçtin',
        icon: Icons.flag_circle_outlined,
        unlocked: completedOrActiveGoals > 0,
      ),
      _KidBadgeItem(
        title: 'Kumbara dolduran',
        subtitle: 'Birikim hedefine para ekledin',
        icon: Icons.savings_outlined,
        unlocked: hasAccumulationProgress || thisMonthNet > 0,
      ),
      _KidBadgeItem(
        title: 'Ders meraklısı',
        subtitle: 'Finans Okulu\'nda bir ders başlattın',
        icon: Icons.school_outlined,
        unlocked: appState.startedLessonIds.isNotEmpty,
      ),
    ];

    final unlockedCount = badges.where((b) => b.unlocked).length;

    return RefreshIndicator(
      onRefresh: appState.reloadAllData,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: <Widget>[
          LedgerSheet(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const StampLabel(
                  text: 'Kumbaranın özeti · Çocuk Modu',
                  icon: Icons.savings_outlined,
                ),
                const SizedBox(height: 10),
                Text(
                  'Merhaba ${appState.effectiveUser?.name ?? ''}! 🌟',
                  style: TextStyle(
                    color: palette.foreground,
                    fontSize: 25,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Harçlığını, harcamalarını ve kumbara hedefini buradan kolayca takip edebilirsin.',
                  style: TextStyle(
                    color: palette.mutedForeground,
                    fontSize: 14,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    ElevatedButton.icon(
                      onPressed: () => appState.navigateTo(
                        AppTab.transactions,
                        transactionMode: 'oneTime',
                      ),
                      icon: const Icon(Icons.add_circle_outline, size: 18),
                      label: const Text('Hareket ekle'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => appState.navigateTo(
                        AppTab.transactions,
                        transactionMode: 'receipt',
                      ),
                      icon: const Icon(Icons.camera_alt_outlined, size: 18),
                      label: const Text('Fiş yükle'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => appState.navigateTo(AppTab.chat),
                      icon: const Icon(Icons.chat_bubble_outline, size: 18),
                      label: const Text('Koç ile konuş'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          // 3 Kid Envelopes
          Row(
            children: <Widget>[
              Expanded(
                child: _MetricEnvelopeCard(
                  label: 'Harçlığın',
                  value: formatKurus(thisMonthIncome),
                  subtitle: 'Bu ay gelen',
                  icon: Icons.volunteer_activism_outlined,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _MetricEnvelopeCard(
                  label: 'Harcadığın',
                  value: formatKurus(thisMonthExpense),
                  subtitle: 'Bu ay çıkan',
                  icon: Icons.shopping_bag_outlined,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          CashEnvelope(
            selected: true,
            child: Row(
              children: <Widget>[
                CircleAvatar(
                  backgroundColor: palette.primary.withValues(alpha: 0.15),
                  child: Icon(Icons.savings_outlined, color: palette.primary),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      const Text(
                        'Kumbarada Kalan Net Durum',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        formatKurus(thisMonthNet),
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                          color: palette.primary,
                        ),
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: () => appState.navigateTo(AppTab.goals),
                  child: const Text('Hedefim →'),
                ),
              ],
            ),
          ),

          // KidBadgesShelf (6 badges)
          const SizedBox(height: 16),
          ReceiptTape(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    const StampLabel(
                      text: 'Rozet rafım',
                      icon: Icons.emoji_events_outlined,
                    ),
                    Text(
                      '$unlockedCount / ${badges.length} rozet açıldı',
                      style: TextStyle(
                        color: palette.mutedForeground,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: badges.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    childAspectRatio: 1.55,
                  ),
                  itemBuilder: (ctx, i) {
                    final badge = badges[i];
                    return Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: badge.unlocked
                            ? palette.primary.withValues(alpha: 0.1)
                            : palette.muted.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: badge.unlocked
                              ? palette.primary
                              : palette.border,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Row(
                            children: <Widget>[
                              Icon(
                                badge.icon,
                                size: 18,
                                color: badge.unlocked
                                    ? palette.primary
                                    : palette.mutedForeground,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  badge.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w900,
                                    fontSize: 12.5,
                                    color: badge.unlocked
                                        ? palette.foreground
                                        : palette.mutedForeground,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const Spacer(),
                          Text(
                            badge.subtitle,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              color: palette.mutedForeground,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ],
            ),
          ),

          // Kid Coach suggestion card
          const SizedBox(height: 16),
          LedgerSheet(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const SectionEyebrow('Koçtan sana ipucu'),
                const SizedBox(height: 6),
                const Text(
                  'Harçlığının küçük bir kısmını önce kumbaraya ayırırsan hedefine çok daha hızlı ulaşırsın!',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 10),
                ElevatedButton.icon(
                  onPressed: () => appState.handoffToCoach(
                    message: 'Harçlığımı nasıl biriktiririm? Kumbarayla anlat.',
                    source: 'kid-dashboard',
                    title: 'Kumbara ipucu',
                  ),
                  icon: const Icon(Icons.auto_awesome, size: 17),
                  label: const Text('Koça kumbara sorusu sor'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _KidBadgeItem {
  const _KidBadgeItem({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.unlocked,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final bool unlocked;
}

class _MetricEnvelopeCard extends StatelessWidget {
  const _MetricEnvelopeCard({
    required this.label,
    required this.value,
    required this.subtitle,
    required this.icon,
    this.onTap,
  });

  final String label;
  final String value;
  final String subtitle;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = LedgerPalette.of(context);
    return CashEnvelope(
      padding: const EdgeInsets.all(13),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: palette.secondaryForeground,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Icon(icon, size: 16, color: palette.primary),
            ],
          ),
          const Spacer(),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: TextStyle(
                color: palette.foreground,
                fontSize: 19,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: palette.mutedForeground,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyDashboardHero extends StatelessWidget {
  const _EmptyDashboardHero({required this.appState});
  final AppState appState;

  @override
  Widget build(BuildContext context) {
    final palette = LedgerPalette.of(context);
    return ReceiptTape(
      highlighted: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const StampLabel(
            text: 'İlk adım · Defter boş',
            icon: Icons.bolt_outlined,
          ),
          const SizedBox(height: 10),
          const Text(
            'Ev bütçesi defterine ilk kaydını ekleyelim',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 4),
          Text(
            'Bir market fişi yükleyebilir, ilk gelir/gider satırını yazabilir veya doğrudan Cüzdan Koçu\'ndan bütçe planı isteyebilirsin.',
            style: TextStyle(color: palette.mutedForeground, fontSize: 13),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              ElevatedButton.icon(
                onPressed: () => appState.navigateTo(
                  AppTab.transactions,
                  transactionMode: 'receipt',
                ),
                icon: const Icon(Icons.receipt_long, size: 16),
                label: const Text('İlk fişini yükle'),
              ),
              OutlinedButton.icon(
                onPressed: () => appState.navigateTo(
                  AppTab.transactions,
                  transactionMode: 'oneTime',
                ),
                icon: const Icon(Icons.add, size: 16),
                label: const Text('Manuel işlem ekle'),
              ),
              OutlinedButton.icon(
                onPressed: () => appState.navigateTo(AppTab.chat),
                icon: const Icon(Icons.chat_outlined, size: 16),
                label: const Text('Koçla konuş'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _InsightBannerCard extends StatelessWidget {
  const _InsightBannerCard({
    required this.insight,
    required this.isRefreshing,
    required this.onRefresh,
    required this.onDismiss,
    required this.onAction,
  });

  final ProactiveInsight? insight;
  final bool isRefreshing;
  final VoidCallback onRefresh;
  final VoidCallback? onDismiss;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final palette = LedgerPalette.of(context);
    return ReceiptTape(
      highlighted: insight != null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              StampLabel(
                text: insight != null
                    ? 'Proaktif koç · ${insight!.severity.labelTR}'
                    : 'Proaktif koç notu',
                icon: Icons.auto_awesome,
                color: insight?.severity == InsightSeverity.critical
                    ? palette.destructive
                    : palette.primary,
              ),
              const Spacer(),
              IconButton(
                tooltip: 'İçgörüyü yenile',
                onPressed: isRefreshing ? null : onRefresh,
                icon: isRefreshing
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.refresh, size: 18),
                visualDensity: VisualDensity.compact,
              ),
              if (onDismiss != null)
                IconButton(
                  tooltip: 'Kapat',
                  onPressed: onDismiss,
                  icon: const Icon(Icons.close, size: 18),
                  visualDensity: VisualDensity.compact,
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (insight == null) ...<Widget>[
            const Text(
              'Açık koç uyarısı kalmadı',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 4),
            Text(
              'Harcama ve abonelik hareketlerin değiştikçe koç yeni içgörüler üretir. Sağ üstten şimdi yenileyebilirsin.',
              style: TextStyle(color: palette.mutedForeground, fontSize: 13),
            ),
          ] else ...<Widget>[
            Text(
              insight!.title,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              insight!.content,
              style: TextStyle(
                color: palette.mutedForeground,
                fontSize: 13,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 10),
            ElevatedButton.icon(
              onPressed: onAction,
              icon: const Icon(Icons.arrow_forward, size: 16),
              label: Text(insight!.actionLabel ?? 'Plan çıkar'),
            ),
          ],
        ],
      ),
    );
  }
}

class _MonthEndProjectionCard extends StatelessWidget {
  const _MonthEndProjectionCard({
    required this.now,
    required this.thisMonthIncome,
    required this.thisMonthExpense,
    required this.recurringExpenseMonthly,
  });

  final DateTime now;
  final int thisMonthIncome;
  final int thisMonthExpense;
  final int recurringExpenseMonthly;

  @override
  Widget build(BuildContext context) {
    final palette = LedgerPalette.of(context);
    final daysInMonth = DateTime(now.year, now.month + 1, 0).day;
    final elapsedDays = now.day.clamp(1, daysInMonth);
    final dailyPace = (thisMonthExpense / elapsedDays).round();
    final projectedTotal = (dailyPace * daysInMonth) > thisMonthExpense
        ? (dailyPace * daysInMonth)
        : thisMonthExpense + (recurringExpenseMonthly ~/ 3);
    final baseline = thisMonthIncome > 0 ? thisMonthIncome : projectedTotal;
    final ratio = baseline > 0
        ? ((projectedTotal / baseline) * 100).round().clamp(0, 100)
        : 0;
    final isOverIncome =
        thisMonthIncome > 0 && projectedTotal > thisMonthIncome;

    return LedgerSheet(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              const SectionEyebrow('Ay sonu projeksiyon bandı'),
              StampLabel(
                text: isOverIncome ? 'Tempo yüksek' : 'Dengeli tempo',
                color: isOverIncome ? palette.destructive : palette.primary,
                tilted: false,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Tahmini ay sonu gideri: ${formatKurus(projectedTotal)}',
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 4),
          Text(
            'Günlük ortalama ${formatKurus(dailyPace)} hızla gidiyorsun (${now.day}/$daysInMonth gün). Bu tahmin kesinleşmiş borç değildir.',
            style: TextStyle(color: palette.mutedForeground, fontSize: 12.5),
          ),
          const SizedBox(height: 10),
          LedgerProgressBar(
            percent: ratio,
            color: isOverIncome ? palette.destructive : palette.primary,
          ),
        ],
      ),
    );
  }
}

class _EnvelopePreviewBoard extends StatelessWidget {
  const _EnvelopePreviewBoard({
    required this.summary,
    required this.onOpenEnvelopes,
  });

  final EnvelopeSummary summary;
  final ValueChanged<String?> onOpenEnvelopes;

  @override
  Widget build(BuildContext context) {
    final palette = LedgerPalette.of(context);
    final openEnvelopes = summary.envelopes
        .where((e) => amountToKurus(e.budgetMonthly) > 0)
        .take(4)
        .toList();

    return LedgerSheet(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  SectionEyebrow('Zarf bütçesi özeti'),
                  SizedBox(height: 3),
                  Text(
                    'Aylık zarflar',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                  ),
                ],
              ),
              TextButton(
                onPressed: () => onOpenEnvelopes(null),
                child: const Text('Zarfları yönet →'),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Kalan toplam zarf limiti: ${formatMoneyTR(summary.totalExpenseRemaining)} · Günlük güvenli harcama: ${formatMoneyTR(summary.dailySafeLimit)} (${summary.daysRemainingInMonth} gün kaldı)',
            style: TextStyle(color: palette.mutedForeground, fontSize: 12.5),
          ),
          const SizedBox(height: 12),
          if (openEnvelopes.isEmpty)
            Text(
              'Henüz açık zarf limiti yok. Zarflar sekmesinden ilk limitini belirleyebilirsin.',
              style: TextStyle(color: palette.mutedForeground, fontSize: 13),
            )
          else
            ...openEnvelopes.map((env) {
              final isOver = env.status == EnvelopeStatus.over;
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => onOpenEnvelopes(env.slug),
                  child: Container(
                    padding: const EdgeInsets.all(11),
                    decoration: BoxDecoration(
                      color: palette.background.withValues(alpha: 0.7),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: palette.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: <Widget>[
                            Text(
                              env.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 13.5,
                              ),
                            ),
                            Text(
                              '${formatMoneyTR(env.spentAmount)} / ${formatMoneyTR(env.budgetMonthly)}',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 12.5,
                                color: isOver
                                    ? palette.destructive
                                    : palette.foreground,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        LedgerProgressBar(
                          percent: env.progressPercent,
                          color:
                              isOver ? palette.destructive : palette.primary,
                          height: 7,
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

class _GoalsPreviewRail extends StatelessWidget {
  const _GoalsPreviewRail({
    required this.goals,
    required this.onOpenGoals,
    required this.onAskCoachPlan,
  });

  final List<SavingGoalProgress> goals;
  final ValueChanged<String?> onOpenGoals;
  final VoidCallback onAskCoachPlan;

  @override
  Widget build(BuildContext context) {
    final palette = LedgerPalette.of(context);
    return ReceiptTape(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  SectionEyebrow('Akıllı hedefler'),
                  SizedBox(height: 3),
                  Text(
                    'Tasarruf ve birikim hedefleri',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
                  ),
                ],
              ),
              TextButton(
                onPressed: () => onOpenGoals(null),
                child: const Text('Tümünü gör'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (goals.isEmpty) ...<Widget>[
            Text(
              'Henüz bir tasarruf veya birikim hedefi açmadın.',
              style: TextStyle(color: palette.mutedForeground, fontSize: 13),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                ElevatedButton.icon(
                  onPressed: () => onOpenGoals(null),
                  icon: const Icon(Icons.flag_outlined, size: 16),
                  label: const Text('Hedef oluştur'),
                ),
                OutlinedButton.icon(
                  onPressed: onAskCoachPlan,
                  icon: const Icon(Icons.auto_awesome, size: 16),
                  label: const Text('Koçtan plan iste'),
                ),
              ],
            ),
          ] else ...<Widget>[
            ...goals.take(3).map((goal) {
              final isAccumulation =
                  goal.goalType == SavingGoalType.accumulation;
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => onOpenGoals(goal.id),
                  child: Container(
                    padding: const EdgeInsets.all(11),
                    decoration: BoxDecoration(
                      color: palette.background.withValues(alpha: 0.7),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: palette.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                goal.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w900,
                                  fontSize: 13.5,
                                ),
                              ),
                            ),
                            Text(
                              '%${goal.progressPercent}',
                              style: TextStyle(
                                color: palette.primary,
                                fontWeight: FontWeight.w900,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          isAccumulation
                              ? '${formatMoneyTR(goal.currentAmount)} / ${formatMoneyTR(goal.targetAmount)} birikti'
                              : '${goal.categoryName} · Aylık kazanç hedefi: ${formatMoneyTR(goal.monthlySavingTarget)}',
                          style: TextStyle(
                            color: palette.mutedForeground,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 6),
                        LedgerProgressBar(
                          percent: goal.progressPercent,
                          height: 7,
                        ),
                      ],
                    ),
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

class _MonthComparisonCard extends StatelessWidget {
  const _MonthComparisonCard({
    required this.thisMonthIncome,
    required this.lastMonthIncome,
    required this.thisMonthExpense,
    required this.lastMonthExpense,
    required this.thisMonthNet,
    required this.lastMonthNet,
  });

  final int thisMonthIncome;
  final int lastMonthIncome;
  final int thisMonthExpense;
  final int lastMonthExpense;
  final int thisMonthNet;
  final int lastMonthNet;

  @override
  Widget build(BuildContext context) {
    final palette = LedgerPalette.of(context);
    return LedgerSheet(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const SectionEyebrow('Dönem karşılaştırması'),
          const SizedBox(height: 4),
          const Text(
            'Bu ay ve geçen ay özeti',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 12),
          _ComparisonRow(
            label: 'Gelir',
            currentValue: formatKurus(thisMonthIncome),
            previousValue: formatKurus(lastMonthIncome),
            color: palette.primary,
          ),
          const SizedBox(height: 8),
          _ComparisonRow(
            label: 'Gider',
            currentValue: formatKurus(thisMonthExpense),
            previousValue: formatKurus(lastMonthExpense),
            color: palette.accent,
          ),
          const SizedBox(height: 8),
          _ComparisonRow(
            label: 'Net Durum',
            currentValue: formatKurus(thisMonthNet),
            previousValue: formatKurus(lastMonthNet),
            color: thisMonthNet >= 0 ? palette.primary : palette.destructive,
          ),
        ],
      ),
    );
  }
}

class _ComparisonRow extends StatelessWidget {
  const _ComparisonRow({
    required this.label,
    required this.currentValue,
    required this.previousValue,
    required this.color,
  });

  final String label;
  final String currentValue;
  final String previousValue;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final palette = LedgerPalette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: palette.background.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: palette.border),
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 8,
            height: 28,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(99),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Text(
                'Bu ay: $currentValue',
                style: const TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 13,
                ),
              ),
              Text(
                'Geçen ay: $previousValue',
                style: TextStyle(
                  color: palette.mutedForeground,
                  fontSize: 11.5,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _BenchmarksSectionCard extends StatelessWidget {
  const _BenchmarksSectionCard({required this.benchmarks});
  final BenchmarksResponse benchmarks;

  @override
  Widget build(BuildContext context) {
    final palette = LedgerPalette.of(context);
    return ReceiptTape(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const StampLabel(
            text: 'Yaklaşık referans · Benzer ailelere göre',
            icon: Icons.balance_outlined,
          ),
          const SizedBox(height: 8),
          Text(
            benchmarks.disclaimer,
            style: TextStyle(color: palette.mutedForeground, fontSize: 12),
          ),
          const SizedBox(height: 10),
          ...benchmarks.items.map((item) {
            final isAbove = item.status == 'above';
            final statusText = item.status == 'below'
                ? 'Aralığın altında'
                : item.status == 'above'
                    ? 'Aralığın üstünde'
                    : 'Tipik aralıkta';
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: palette.background.withValues(alpha: 0.7),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: palette.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        Text(
                          item.categoryName,
                          style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 13.5,
                          ),
                        ),
                        StampLabel(
                          text: statusText,
                          color:
                              isAbove ? palette.destructive : palette.primary,
                          tilted: false,
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Senin harcaman: ${formatMoneyTR(item.userSpent)} · Tipik aralık: ${formatMoneyTR(item.typicalRangeMin)} – ${formatMoneyTR(item.typicalRangeMax)}',
                      style: TextStyle(
                        color: palette.mutedForeground,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      item.summary,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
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
