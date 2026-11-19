import 'package:cuzdan_kocu/core/theme/app_colors.dart';
import 'package:cuzdan_kocu/core/utils/category_groups.dart';
import 'package:cuzdan_kocu/core/utils/format.dart';
import 'package:cuzdan_kocu/core/utils/recurring_analysis.dart';
import 'package:cuzdan_kocu/core/widgets/ledger_surfaces.dart';
import 'package:cuzdan_kocu/features/dashboard/widgets/dashboard_subtabs.dart';
import 'package:cuzdan_kocu/features/transactions/widgets/transaction_edit_sheet.dart';
import 'package:cuzdan_kocu/models/finance_models.dart';
import 'package:cuzdan_kocu/state/dashboard_controller.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Detailed Income/Expense analytics screen (`/income-expense`) matching
/// `IncomeExpenseClient.tsx`.
class IncomeExpenseScreen extends ConsumerStatefulWidget {
  const IncomeExpenseScreen({super.key});

  @override
  ConsumerState<IncomeExpenseScreen> createState() =>
      _IncomeExpenseScreenState();
}

class _IncomeExpenseScreenState extends ConsumerState<IncomeExpenseScreen> {
  String _activeType = 'expense'; // 'expense' | 'income'
  late String _startDate; // YYYY-MM-DD or ''
  late String _endDate; // YYYY-MM-DD or ''
  String? _selectedSubscriptionId;

  @override
  void initState() {
    super.initState();
    final (start, end) = istanbulCalendarMonthRange(monthOffset: 0);
    _startDate = start;
    _endDate = end;
  }

  void _applyPreset(String preset) {
    setState(() {
      switch (preset) {
        case 'this_month':
          final (s, e) = istanbulCalendarMonthRange(monthOffset: 0);
          _startDate = s;
          _endDate = e;
        case 'last_month':
          final (s, e) = istanbulCalendarMonthRange(monthOffset: -1);
          _startDate = s;
          _endDate = e;
        case 'last_3_months':
          final (s, e) = istanbulLast3MonthsRange();
          _startDate = s;
          _endDate = e;
        case 'all':
          _startDate = '';
          _endDate = '';
      }
    });
  }

  String _activePresetKey() {
    if (_startDate.isEmpty && _endDate.isEmpty) return 'all';
    final thisM = istanbulCalendarMonthRange(monthOffset: 0);
    if (_startDate == thisM.$1 && _endDate == thisM.$2) return 'this_month';
    final lastM = istanbulCalendarMonthRange(monthOffset: -1);
    if (_startDate == lastM.$1 && _endDate == lastM.$2) return 'last_month';
    final last3 = istanbulLast3MonthsRange();
    if (_startDate == last3.$1 && _endDate == last3.$2) return 'last_3_months';
    return 'custom';
  }

  Future<void> _pickDate({required bool isStart}) async {
    final currentStr = isStart ? _startDate : _endDate;
    final initial =
        tryParseIsoDateTime(currentStr)?.toLocal() ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2015),
      lastDate: DateTime(2035),
      locale: const Locale('tr', 'TR'),
    );
    if (picked == null) return;
    setState(() {
      if (isStart) {
        _startDate = formatIsoDateOnly(picked);
      } else {
        _endDate = formatIsoDateOnly(picked);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final dash = ref.watch(dashboardProvider);
    final c = context.colors;

    final invalidRange =
        _startDate.isNotEmpty &&
        _endDate.isNotEmpty &&
        _startDate.compareTo(_endDate) > 0;

    final rangeTransactions = invalidRange
        ? const <TransactionModel>[]
        : dash.transactions.where((tx) {
            final key = istanbulDateKey(tx.occurredAt);
            if (_startDate.isNotEmpty && key.compareTo(_startDate) < 0) {
              return false;
            }
            if (_endDate.isNotEmpty && key.compareTo(_endDate) > 0) {
              return false;
            }
            return true;
          }).toList();

    final typedAll = dash.transactions
        .where((t) => t.type == _activeType)
        .toList();
    final rangeTyped = rangeTransactions
        .where((t) => t.type == _activeType)
        .toList();

    final rangeTotalKurus = rangeTyped.fold<int>(
      0,
      (s, t) => s + amountToKurus(t.amount),
    );
    final allTotalKurus = typedAll.fold<int>(
      0,
      (s, t) => s + amountToKurus(t.amount),
    );
    final typeCategoryCount = categoriesForType(
      dash.categories,
      _activeType,
    ).length;

    final rangeSummaryLabel = invalidRange
        ? 'Tarih aralığını düzelt'
        : (_startDate.isEmpty && _endDate.isEmpty)
        ? 'Tüm kayıtlar'
        : (_startDate.isNotEmpty && _endDate.isNotEmpty)
        ? '${formatDateKeyTR(_startDate)} - ${formatDateKeyTR(_endDate)}'
        : _startDate.isNotEmpty
        ? '${formatDateKeyTR(_startDate)} sonrası'
        : '${formatDateKeyTR(_endDate)} öncesi';

    // Month-by-month breakdown (last 6 months in range)
    final monthlyBuckets = <String, ({int income, int expense})>{};
    for (final tx in rangeTransactions) {
      final mk = istanbulMonthKey(tx.occurredAt);
      if (mk.isEmpty) continue;
      final prev = monthlyBuckets[mk] ?? (income: 0, expense: 0);
      final k = amountToKurus(tx.amount);
      monthlyBuckets[mk] = tx.type == 'income'
          ? (income: prev.income + k, expense: prev.expense)
          : (income: prev.income, expense: prev.expense + k);
    }
    final monthEntries = monthlyBuckets.entries.toList()
      ..sort((a, b) => b.key.compareTo(a.key));
    final visibleMonths = monthEntries.take(6).toList();

    // Category distribution for rangeTyped
    final catTotalsMap = <String, int>{};
    for (final tx in rangeTyped) {
      final name = dash.categoryNameById(tx.categoryId);
      catTotalsMap[name] = (catTotalsMap[name] ?? 0) + amountToKurus(tx.amount);
    }
    final catBreakdown = catTotalsMap.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    // Selected subscription for recurring history analysis
    final selectedSub = dash.subscriptions.isEmpty
        ? null
        : dash.subscriptions.firstWhere(
            (s) => s.id == _selectedSubscriptionId,
            orElse: () => dash.subscriptions.first,
          );
    final selectedHistory = selectedSub != null
        ? subscriptionPaymentHistory(rangeTransactions, selectedSub)
        : const <TransactionModel>[];
    final selectedPaidTotal = selectedSub != null
        ? subscriptionPaidTotal(rangeTransactions, selectedSub)
        : 0;
    final selectedIncrease = selectedSub != null
        ? subscriptionLatestIncrease(rangeTransactions, selectedSub)
        : null;

    final presetKey = _activePresetKey();

    return RefreshIndicator(
      onRefresh: () => ref.read(dashboardProvider.notifier).load(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
        children: <Widget>[
          const DashboardSubtabs(activeRoute: '/income-expense'),
          const SizedBox(height: 14),
          LedgerSheet(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const StampLabel(text: 'Detay defteri'),
                const SizedBox(height: 10),
                Text(
                  'Gelir ve giderleri ayrı ayrı incele.',
                  style: Theme.of(context).textTheme.displaySmall,
                ),
                const SizedBox(height: 6),
                Text(
                  'Özet panel kısa kalır; burada dağılımları, tarihli kayıtları ve tekrarlayan kayıt geçmişini daha ayrıntılı görebilirsin.',
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(color: c.mutedForeground),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          // Type Toggle (Giderler | Gelirler)
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: c.card,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: c.border),
            ),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: _SegmentButton(
                    icon: LucideIcons.arrowDownRight,
                    label: 'Giderler',
                    selected: _activeType == 'expense',
                    onTap: () => setState(() => _activeType = 'expense'),
                  ),
                ),
                Expanded(
                  child: _SegmentButton(
                    icon: LucideIcons.arrowUpRight,
                    label: 'Gelirler',
                    selected: _activeType == 'income',
                    onTap: () => setState(() => _activeType = 'income'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          // Date Range Filter Card
          ReceiptTapeCard(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Icon(LucideIcons.calendarDays, size: 15, color: c.primary),
                    const SizedBox(width: 6),
                    Text(
                      'TARİH ARALIĞI',
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                    const Spacer(),
                    Text(
                      rangeSummaryLabel,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: c.primary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Defterin hangi günlerini görmek istiyorsun?',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: <Widget>[
                    for (final entry in const <(String, String)>[
                      ('this_month', 'Bu ay'),
                      ('last_month', 'Geçen ay'),
                      ('last_3_months', 'Son 3 ay'),
                      ('all', 'Tüm kayıtlar'),
                    ])
                      ChoiceChip(
                        label: Text(entry.$2),
                        selected: presetKey == entry.$1,
                        selectedColor: c.primary,
                        labelStyle: TextStyle(
                          color: presetKey == entry.$1
                              ? c.primaryForeground
                              : c.foreground,
                          fontWeight: FontWeight.w700,
                          fontSize: 12.5,
                        ),
                        onSelected: (_) => _applyPreset(entry.$1),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _pickDate(isStart: true),
                        icon: const Icon(LucideIcons.calendar, size: 15),
                        label: Text(
                          _startDate.isEmpty
                              ? 'Başlangıç'
                              : formatDateKeyTR(_startDate),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _pickDate(isStart: false),
                        icon: const Icon(LucideIcons.calendar, size: 15),
                        label: Text(
                          _endDate.isEmpty
                              ? 'Bitiş'
                              : formatDateKeyTR(_endDate),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    TextButton(
                      onPressed: () => _applyPreset('all'),
                      child: const Text('Temizle'),
                    ),
                  ],
                ),
                if (invalidRange) ...<Widget>[
                  const SizedBox(height: 10),
                  const ErrorCallout(
                    message: 'Başlangıç tarihi, bitiş tarihinden sonra olamaz.',
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
          // 4 KPI Cards
          Row(
            children: <Widget>[
              Expanded(
                child: CashEnvelopeCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Seçili aralık',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 4),
                      MoneyText(
                        formatKurus(rangeTotalKurus),
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w900),
                      ),
                      Text(
                        '${_activeType == 'income' ? 'Gelir toplamı' : 'Gider toplamı'} / $rangeSummaryLabel',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall
                            ?.copyWith(fontSize: 11),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: CashEnvelopeCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Tüm kayıtlar',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 4),
                      MoneyText(
                        formatKurus(allTotalKurus),
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w900),
                      ),
                      Text(
                        'Son 100 işlem içinde',
                        style: Theme.of(context).textTheme.bodySmall
                            ?.copyWith(fontSize: 11),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Expanded(
                child: CashEnvelopeCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Kategori seti',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '$typeCategoryCount',
                        style: Theme.of(context).textTheme.titleLarge
                            ?.copyWith(fontWeight: FontWeight.w900),
                      ),
                      Text(
                        _activeType == 'income'
                            ? 'Gelire özel seçenek'
                            : 'Gidere özel seçenek',
                        style: Theme.of(context).textTheme.bodySmall
                            ?.copyWith(fontSize: 11),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: CashEnvelopeCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Tekrarlayan net',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 4),
                      MoneyText(
                        formatKurus(dash.recurringMonthlyNetTotal),
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w900),
                      ),
                      Text(
                        'Gelir ${formatKurus(dash.recurringMonthlyIncomeTotal)} / gider ${formatKurus(dash.recurringMonthlyExpenseTotal)}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall
                            ?.copyWith(fontSize: 11),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          // Month-by-Month Breakdown
          LedgerCard(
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
                            'AY AY AYRIM',
                            style: Theme.of(context).textTheme.labelSmall,
                          ),
                          Text(
                            'Gelir, gider ve net durum',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                        ],
                      ),
                    ),
                    StampLabel(
                      text: (_startDate.isNotEmpty || _endDate.isNotEmpty)
                          ? 'Seçili aralık'
                          : 'Son 6 ay',
                      rotate: false,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (visibleMonths.isEmpty)
                  Text(
                    'Seçili tarihlerde gelir veya gider yok. Aralığı genişletebilir ya da yeni kayıt ekleyebilirsin.',
                    style: Theme.of(context).textTheme.bodySmall,
                  )
                else
                  for (final entry in visibleMonths) ...<Widget>[
                    Container(
                      padding: const EdgeInsets.all(12),
                      margin: const EdgeInsets.only(bottom: 8),
                      decoration: BoxDecoration(
                        color: c.muted.withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            formatMonthKeyTR(entry.key),
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: <Widget>[
                              Expanded(
                                child: _SmallAmountLabel(
                                  label: 'Gelir',
                                  value: formatKurus(entry.value.income),
                                  color: c.primary,
                                ),
                              ),
                              Expanded(
                                child: _SmallAmountLabel(
                                  label: 'Gider',
                                  value: formatKurus(entry.value.expense),
                                  color: c.foreground,
                                ),
                              ),
                              Expanded(
                                child: _SmallAmountLabel(
                                  label: 'Net',
                                  value: formatKurus(
                                    entry.value.income - entry.value.expense,
                                  ),
                                  color:
                                      (entry.value.income -
                                              entry.value.expense) >=
                                          0
                                      ? c.primary
                                      : c.destructive,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
              ],
            ),
          ),
          const SizedBox(height: 14),
          // Category Distribution Donut
          LedgerCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'SEÇİLİ ARALIK',
                  style: Theme.of(context).textTheme.labelSmall,
                ),
                Text(
                  'Kategori dağılımı',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 14),
                if (catBreakdown.isEmpty || rangeTotalKurus == 0)
                  Text(
                    'Seçili tarihlerde ${_activeType == 'income' ? 'gelir' : 'gider'} yok. Aralığı değiştirdiğinde grafik de birlikte güncellenir.',
                    style: Theme.of(context).textTheme.bodySmall,
                  )
                else ...<Widget>[
                  SizedBox(
                    height: 190,
                    child: PieChart(
                      PieChartData(
                        sectionsSpace: 2,
                        centerSpaceRadius: 48,
                        sections: List<PieChartSectionData>.generate(
                          catBreakdown.length,
                          (i) => PieChartSectionData(
                            value: catBreakdown[i].value.toDouble(),
                            color:
                                c.chatChartPalette[i %
                                    c.chatChartPalette.length],
                            radius: 38,
                            showTitle: false,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  for (var i = 0; i < catBreakdown.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        children: <Widget>[
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color:
                                  c.chatChartPalette[i %
                                      c.chatChartPalette.length],
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              catBreakdown[i].key,
                              style: Theme.of(context).textTheme.titleSmall,
                            ),
                          ),
                          MoneyText(
                            '${formatKurus(catBreakdown[i].value)} / %${((catBreakdown[i].value / rangeTotalKurus) * 100).toStringAsFixed(1).replaceAll('.', ',')}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
          // Editable Dated Transaction List
          LedgerCard(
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
                            'TARİHLİ LİSTE',
                            style: Theme.of(context).textTheme.labelSmall,
                          ),
                          Text(
                            'Kayıt ayrıntıları',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                        ],
                      ),
                    ),
                    const StampLabel(text: 'Düzenlenebilir', rotate: false),
                  ],
                ),
                const SizedBox(height: 12),
                if (rangeTyped.isEmpty)
                  Text(
                    'Seçili tarihlerde bu türde kayıt yok. Farklı bir aralık seçebilir ya da yeni gelir/gider ekleyebilirsin.',
                    style: Theme.of(context).textTheme.bodySmall,
                  )
                else
                  for (final tx in rangeTyped) ...<Widget>[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      margin: const EdgeInsets.only(bottom: 8),
                      decoration: BoxDecoration(
                        color: c.background.withValues(alpha: 0.72),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: c.border.withValues(alpha: 0.65),
                        ),
                      ),
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  tx.merchant ??
                                      tx.description ??
                                      'İsimsiz işlem',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.titleSmall,
                                ),
                                Text(
                                  '${formatDateTR(tx.occurredAt)} / ${dash.categoryNameById(tx.categoryId)}',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          MoneyText(
                            formatTransactionAmount(tx.amount, tx.type),
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                          IconButton(
                            tooltip: 'İşlemi düzenle',
                            visualDensity: VisualDensity.compact,
                            onPressed: () {
                              showModalBottomSheet<void>(
                                context: context,
                                isScrollControlled: true,
                                useSafeArea: true,
                                backgroundColor: Colors.transparent,
                                builder: (_) => TransactionEditSheet(
                                  transaction: tx,
                                  categories: dash.categories,
                                ),
                              );
                            },
                            icon: const Icon(LucideIcons.pencil, size: 16),
                          ),
                        ],
                      ),
                    ),
                  ],
              ],
            ),
          ),
          const SizedBox(height: 14),
          // Recurring History & Price Increase Analysis
          LedgerCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'TEKRARLAYAN KAYIT ANALİZİ',
                  style: Theme.of(context).textTheme.labelSmall,
                ),
                Text(
                  'Geçmiş kayıt ve artış özeti',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                if (dash.subscriptions.isEmpty)
                  Text(
                    'Düzenli gelir veya ödeme eklediğinde geçmiş kayıt tahmini burada görünür.',
                    style: Theme.of(context).textTheme.bodySmall,
                  )
                else ...<Widget>[
                  SizedBox(
                    height: 44,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: dash.subscriptions.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (ctx, i) {
                        final sub = dash.subscriptions[i];
                        final active = selectedSub?.id == sub.id;
                        return ChoiceChip(
                          label: Text(sub.name),
                          selected: active,
                          selectedColor: c.primary,
                          labelStyle: TextStyle(
                            color: active ? c.primaryForeground : c.foreground,
                            fontWeight: FontWeight.w700,
                          ),
                          onSelected: (_) =>
                              setState(() => _selectedSubscriptionId = sub.id),
                        );
                      },
                    ),
                  ),
                  if (selectedSub != null) ...<Widget>[
                    const SizedBox(height: 14),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                selectedSub.name,
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              Text(
                                '${selectedSub.recurrenceLabel} / aylık etki ${formatTransactionAmount(selectedSub.monthlyEquivalent, selectedSub.type)}',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        StampLabel(
                          text: selectedSub.isActive ? 'Aktif' : 'Pasif',
                          rotate: false,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: _SmallMetricBox(
                            label: 'Geçmiş toplam',
                            value: formatKurus(
                              selectedSub.type == 'income'
                                  ? selectedPaidTotal
                                  : -selectedPaidTotal,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _SmallMetricBox(
                            label: 'Eşleşen kayıt',
                            value: '${selectedHistory.length}',
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _SmallMetricBox(
                            label: 'Son artış',
                            value: selectedIncrease == null
                                ? 'Yok'
                                : formatKurus(selectedIncrease),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    if (selectedHistory.isEmpty)
                      Text(
                        'Bu tekrarlayan kayıt için geçmiş işlem eşleşmedi. Aynı kaynak veya benzer tutarla işlem eklediğinde grafik oluşur.',
                        style: Theme.of(context).textTheme.bodySmall,
                      )
                    else
                      _SubscriptionHistoryBarChart(
                        history: selectedHistory.reversed.toList(),
                      ),
                  ],
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SegmentButton extends StatelessWidget {
  const _SegmentButton({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: selected ? c.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Icon(
              icon,
              size: 16,
              color: selected ? c.primaryForeground : c.mutedForeground,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                color: selected ? c.primaryForeground : c.foreground,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SmallAmountLabel extends StatelessWidget {
  const _SmallAmountLabel({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 11),
        ),
        MoneyText(
          value,
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
            fontSize: 13,
            color: color,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}

class _SmallMetricBox extends StatelessWidget {
  const _SmallMetricBox({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: c.muted.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(fontSize: 11),
          ),
          const SizedBox(height: 4),
          MoneyText(
            value,
            style: Theme.of(context).textTheme.titleSmall
                ?.copyWith(fontSize: 13, fontWeight: FontWeight.w900),
          ),
        ],
      ),
    );
  }
}

class _SubscriptionHistoryBarChart extends StatelessWidget {
  const _SubscriptionHistoryBarChart({required this.history});

  final List<TransactionModel> history;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SizedBox(
      height: 170,
      child: BarChart(
        BarChartData(
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            getDrawingHorizontalLine: (_) =>
                FlLine(color: c.border.withValues(alpha: 0.45), strokeWidth: 1),
          ),
          borderData: FlBorderData(show: false),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            leftTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            rightTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                getTitlesWidget: (value, meta) {
                  final idx = value.toInt();
                  if (idx < 0 || idx >= history.length) {
                    return const SizedBox.shrink();
                  }
                  final dt = formatDateTR(history[idx].occurredAt);
                  return Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      dt.substring(0, 5),
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(fontSize: 10),
                    ),
                  );
                },
              ),
            ),
          ),
          barTouchData: BarTouchData(
            touchTooltipData: BarTouchTooltipData(
              getTooltipColor: (_) => c.foreground,
              getTooltipItem: (group, _, rod, _) {
                final tx = history[group.x.toInt()];
                return BarTooltipItem(
                  '${formatDateTR(tx.occurredAt)}\n${formatKurus(amountToKurus(tx.amount))}',
                  TextStyle(
                    color: c.background,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                );
              },
            ),
          ),
          barGroups: List<BarChartGroupData>.generate(
            history.length,
            (i) => BarChartGroupData(
              x: i,
              barRods: <BarChartRodData>[
                BarChartRodData(
                  toY: amountToKurus(history[i].amount) / 100.0,
                  color: c.primary,
                  width: 22,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(7),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
