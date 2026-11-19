import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/format/datetime_tr.dart';
import '../../core/format/money.dart';
import '../../core/format/recurring_analysis.dart';
import '../../core/models/models.dart';
import '../../core/network/api_client.dart';
import '../../state/app_state.dart';
import '../../theme/ledger_surfaces.dart';
import '../../theme/ledger_tokens.dart';
import '../../widgets/charts/spending_donut_chart.dart';
import '../../widgets/common/transaction_edit_sheet.dart';

class IncomeExpenseScreen extends StatefulWidget {
  const IncomeExpenseScreen({super.key});

  @override
  State<IncomeExpenseScreen> createState() => _IncomeExpenseScreenState();
}

class _IncomeExpenseScreenState extends State<IncomeExpenseScreen> {
  String _preset = 'thisMonth';
  late DateTime _startDate;
  late DateTime _endDate;
  String _focusType = 'expense';

  List<AppTransaction> _transactions = const [];
  List<Category> _categories = const [];
  List<Subscription> _subscriptions = const [];
  String? _selectedSubId;
  bool _loading = true;
  String? _error;
  int _lastRevision = -1;

  @override
  void initState() {
    super.initState();
    final range = datePresetRange('thisMonth');
    final fallback = istanbulNow();
    _startDate = DateTime.tryParse(range.start) ?? DateTime(fallback.year, fallback.month, 1);
    _endDate = DateTime.tryParse(range.end) ?? fallback;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final appState = context.watch<AppState>();
    if (_lastRevision != appState.dataRevision) {
      _lastRevision = appState.dataRevision;
      unawaited(_loadData());
    }
  }

  Future<void> _loadData() async {
    final appState = context.read<AppState>();
    if (!appState.isAuthenticated) return;
    if (_transactions.isEmpty && mounted) setState(() => _loading = true);

    try {
      // Load up to 200 recent transactions via clean backend pagination.
      final firstPageFuture = appState.api.get<List<AppTransaction>>(
        '/api/transactions?limit=100&offset=0',
        (json) => (json as List)
            .map((e) => AppTransaction.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
      );
      final catsFuture = appState.api.get<List<Category>>(
        '/api/categories',
        (json) => (json as List)
            .map((e) => Category.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
      );
      final subsFuture = appState.api.get<List<Subscription>>(
        '/api/subscriptions',
        (json) => (json as List)
            .map((e) => Subscription.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
      );

      final page1 = await firstPageFuture;
      var allTxs = List<AppTransaction>.from(page1);
      if (page1.length == 100) {
        final page2 = await appState.api.get<List<AppTransaction>>(
          '/api/transactions?limit=100&offset=100',
          (json) => (json as List)
              .map((e) => AppTransaction.fromJson(Map<String, dynamic>.from(e as Map)))
              .toList(),
        );
        allTxs.addAll(page2);
      }

      final cats = await catsFuture;
      final subs = await subsFuture;
      if (!mounted) return;
      setState(() {
        _transactions = allTxs;
        _categories = cats;
        _subscriptions = subs;
        _selectedSubId ??= subs.isNotEmpty ? subs.first.id : null;
        _loading = false;
        _error = null;
      });
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _error = err is ApiError ? err.detail : 'Analiz verileri yüklenemedi.';
        _loading = false;
      });
    }
  }

  void _applyPreset(String preset) {
    final range = datePresetRange(preset);
    setState(() {
      _preset = preset;
      if (preset == 'all') {
        _startDate = DateTime(2015, 1, 1);
        _endDate = istanbulNow();
      } else {
        final fallback = istanbulNow();
        _startDate = DateTime.tryParse(range.start) ?? DateTime(2015, 1, 1);
        _endDate = DateTime.tryParse(range.end) ?? fallback;
      }
    });
  }

  Future<void> _pickBoundaryDate({required bool isStart}) async {
    final initial = isStart ? _startDate : _endDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2015),
      lastDate: istanbulNow().add(const Duration(days: 365)),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _preset = 'custom';
      if (isStart) {
        _startDate = picked;
        if (_startDate.isAfter(_endDate)) _endDate = _startDate;
      } else {
        _endDate = picked;
        if (_endDate.isBefore(_startDate)) _startDate = _endDate;
      }
    });
  }

  String _categoryName(String? id) {
    if (id == null) return 'Diğer';
    for (final c in _categories) {
      if (c.id == id) return c.name;
    }
    return 'Diğer';
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final palette = context.ledger;

    final startKey = formatIsoDateOnly(_startDate);
    final endKey = formatIsoDateOnly(_endDate);

    final inRange = _preset == 'all'
        ? _transactions
        : _transactions.where((tx) {
            final d = istanbulDateKey(tx.occurredAt);
            return d.compareTo(startKey) >= 0 && d.compareTo(endKey) <= 0;
          }).toList();

    final incomeKurus = inRange
        .where((tx) => tx.type == 'income')
        .fold<int>(0, (s, tx) => s + amountToKurus(tx.amount));
    final expenseKurus = inRange
        .where((tx) => tx.type == 'expense')
        .fold<int>(0, (s, tx) => s + amountToKurus(tx.amount));
    final netKurus = incomeKurus - expenseKurus;

    final recurringMonthlyEstimate = _subscriptions
        .where((s) => s.isActive && s.type == _focusType)
        .fold<int>(0, (s, sub) => s + subscriptionMonthlyEstimateKurus(sub));

    final focusTxs = inRange.where((tx) => tx.type == _focusType).toList();
    final focusTotal = _focusType == 'income' ? incomeKurus : expenseKurus;

    // Group category totals for the active filter & focus type
    final catMap = <String, int>{};
    for (final tx in focusTxs) {
      final name = _categoryName(tx.categoryId);
      catMap[name] = (catMap[name] ?? 0) + amountToKurus(tx.amount);
    }
    final categoryTotals = catMap.entries.map((e) {
      final pct = focusTotal > 0 ? (e.value / focusTotal) * 100 : 0.0;
      return TransactionCategoryTotal(
        categoryId: null,
        categoryName: e.key,
        amount: (e.value / 100).toStringAsFixed(2),
        percentage: pct.toStringAsFixed(1),
      );
    }).toList()
      ..sort((a, b) => amountToKurus(b.amount).compareTo(amountToKurus(a.amount)));

    // Monthly breakdown map
    final monthTotals = <String, ({int income, int expense})>{};
    for (final tx in inRange) {
      final key = istanbulMonthKey(tx.occurredAt);
      if (key.isEmpty) continue;
      final cur = monthTotals[key] ?? (income: 0, expense: 0);
      final k = amountToKurus(tx.amount);
      monthTotals[key] = tx.type == 'income'
          ? (income: cur.income + k, expense: cur.expense)
          : (income: cur.income, expense: cur.expense + k);
    }
    final monthKeys = monthTotals.keys.toList()..sort((a, b) => b.compareTo(a));

    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
        children: [
          if (_error != null) ...[
            ErrorBanner(message: _error!, onDismiss: () => setState(() => _error = null)),
            const SizedBox(height: 12),
          ],
          LedgerSheet(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Eyebrow('Tarih aralığı ve yön'),
                const SizedBox(height: 4),
                Text('Gelir ve gider analizi', style: context.displayStyle(size: 20)),
                const SizedBox(height: 12),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final (key, label) in const [
                        ('thisMonth', 'Bu ay'),
                        ('lastMonth', 'Geçen ay'),
                        ('last3Months', 'Son 3 ay'),
                        ('all', 'Tüm kayıtlar'),
                      ]) ...[
                        ChoiceChip(
                          label: Text(label),
                          selected: _preset == key,
                          onSelected: (_) => _applyPreset(key),
                        ),
                        const SizedBox(width: 6),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                if (_preset != 'all')
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _pickBoundaryDate(isStart: true),
                          icon: const Icon(Icons.date_range_outlined, size: 16),
                          label: Text('Başlangıç: ${formatDateFromDateTimeTR(_startDate)}'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _pickBoundaryDate(isStart: false),
                          icon: const Icon(Icons.event_outlined, size: 16),
                          label: Text('Bitiş: ${formatDateFromDateTimeTR(_endDate)}'),
                        ),
                      ),
                    ],
                  ),
                const SizedBox(height: 10),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'expense', label: Text('Giderler')),
                    ButtonSegment(value: 'income', label: Text('Gelirler')),
                  ],
                  selected: {_focusType},
                  onSelectionChanged: (sel) => setState(() => _focusType = sel.first),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          // 4 Cash Envelopes matching web metrics
          GridView.count(
            crossAxisCount: MediaQuery.sizeOf(context).width >= 680 ? 4 : 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: 1.45,
            children: [
              CashEnvelope(
                padding: const EdgeInsets.all(12),
                highlight: _focusType == 'income',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text('Toplam gelir', style: Theme.of(context).textTheme.labelSmall),
                    const SizedBox(height: 6),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(formatKurus(incomeKurus), style: context.displayStyle(size: 18, color: palette.primary)),
                    ),
                  ],
                ),
              ),
              CashEnvelope(
                padding: const EdgeInsets.all(12),
                highlight: _focusType == 'expense',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text('Toplam gider', style: Theme.of(context).textTheme.labelSmall),
                    const SizedBox(height: 6),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(formatKurus(expenseKurus), style: context.displayStyle(size: 18)),
                    ),
                  ],
                ),
              ),
              CashEnvelope(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text('Dönem neti', style: Theme.of(context).textTheme.labelSmall),
                    const SizedBox(height: 6),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        formatKurus(netKurus),
                        style: context.displayStyle(
                          size: 18,
                          color: netKurus >= 0 ? palette.primary : palette.destructive,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              CashEnvelope(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text('Aylık tekrar tahmini', style: Theme.of(context).textTheme.labelSmall),
                    const SizedBox(height: 6),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(formatKurus(recurringMonthlyEstimate), style: context.displayStyle(size: 18)),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SpendingDonutChart(
            totals: categoryTotals,
            title: _focusType == 'income' ? 'Gelir kategori dağılımı' : 'Gider kategori dağılımı',
            eyebrow: 'Seçili dönem kırılımı',
            emptyTitle: 'Bu dönem için kayıt yok',
            emptyDescription: 'Tarih filtresini genişletmeyi veya yeni işlem eklemeyi deneyebilirsin.',
          ),
          const SizedBox(height: 14),
          if (monthKeys.isNotEmpty) ...[
            LedgerSheet(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Eyebrow('Aylık toplamlar'),
                  const SizedBox(height: 4),
                  Text('Ay bazında gelir / gider', style: context.displayStyle(size: 20)),
                  const SizedBox(height: 10),
                  for (final mk in monthKeys.take(6)) ...[
                    Builder(
                      builder: (context) {
                        final parts = mk.split('-');
                        final label = parts.length == 2
                            ? formatShortMonthTR(int.parse(parts[0]), int.parse(parts[1]))
                            : mk;
                        final row = monthTotals[mk]!;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 72,
                                child: Text(label, style: Theme.of(context).textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w800)),
                              ),
                              Expanded(
                                child: Text(
                                  '+${formatKurus(row.income)}',
                                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: palette.primary,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              Text(
                                '-${formatKurus(row.expense)}',
                                style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w800),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),
          ],
          if (_subscriptions.isNotEmpty) ...[
            _buildRecurringHistoryCard(context, palette),
            const SizedBox(height: 14),
          ],
          LedgerSheet(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Eyebrow(_focusType == 'income' ? 'Dönem gelirleri' : 'Dönem giderleri'),
                const SizedBox(height: 4),
                Text('Kayıtlar (${focusTxs.length})', style: context.displayStyle(size: 20)),
                const SizedBox(height: 10),
                if (_loading && _transactions.isEmpty)
                  const Center(child: Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator()))
                else if (focusTxs.isEmpty)
                  Text(
                    'Bu aralıkta gösterilecek kayıt yok.',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(color: palette.mutedForeground),
                  )
                else
                  for (final tx in focusTxs) ...[
                    InkWell(
                      onTap: () async {
                        final updated = await showTransactionEditSheet(
                          context,
                          api: appState.api,
                          transaction: tx,
                          categories: _categories,
                        );
                        if (updated != null) appState.notifyDataChanged();
                      },
                      borderRadius: BorderRadius.circular(14),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    tx.merchant ?? tx.description ?? _categoryName(tx.categoryId),
                                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w800),
                                  ),
                                  Text(
                                    '${_categoryName(tx.categoryId)} · ${formatDateTR(tx.occurredAt)}',
                                    style: Theme.of(context).textTheme.labelSmall?.copyWith(color: palette.mutedForeground),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              formatKurus(amountToKurus(tx.amount)),
                              style: context.displayStyle(
                                size: 15,
                                color: tx.type == 'income' ? palette.primary : palette.foreground,
                              ),
                            ),
                            const SizedBox(width: 4),
                            Icon(Icons.edit_outlined, size: 16, color: palette.mutedForeground),
                          ],
                        ),
                      ),
                    ),
                    Divider(height: 1, color: palette.border.withValues(alpha: 0.4)),
                  ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRecurringHistoryCard(BuildContext context, LedgerPalette palette) {
    final selected = _subscriptions.firstWhere(
      (s) => s.id == _selectedSubId,
      orElse: () => _subscriptions.first,
    );
    final history = subscriptionPaymentHistory(selected, _transactions);
    final totalPaid = subscriptionPaidTotalKurus(selected, _transactions);
    final latestIncrease = subscriptionLatestIncrease(selected, _transactions);
    final maxItem = history.fold<int>(1, (m, tx) => math.max(m, amountToKurus(tx.amount)));

    return LedgerSheet(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Eyebrow('Tekrarlayan ödeme geçmişi'),
          const SizedBox(height: 4),
          Text('Plan bazlı fiyat ve ödeme analizi', style: context.displayStyle(size: 20)),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            initialValue: selected.id,
            decoration: const InputDecoration(labelText: 'Plan seç'),
            items: _subscriptions
                .map((s) => DropdownMenuItem(value: s.id, child: Text('${s.name} (${s.recurrenceLabel})')))
                .toList(),
            onChanged: (v) {
              if (v != null) setState(() => _selectedSubId = v);
            },
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Toplam ödeme: ${formatKurus(totalPaid)}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
              if (latestIncrease != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: (latestIncrease.deltaKurus > 0 ? palette.destructive : palette.primary)
                        .withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    latestIncrease.deltaKurus > 0
                        ? 'Son artış: +${formatKurus(latestIncrease.deltaKurus)}'
                        : 'Son düşüş: -${formatKurus(latestIncrease.deltaKurus.abs())}',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: latestIncrease.deltaKurus > 0 ? palette.destructive : palette.primary,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (history.isEmpty)
            Text(
              'Bu planla eşleşen geçmiş işlem henüz yok.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: palette.mutedForeground),
            )
          else
            for (final tx in history.take(6)) ...[
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    SizedBox(
                      width: 82,
                      child: Text(
                        formatDateTR(tx.occurredAt),
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(color: palette.mutedForeground),
                      ),
                    ),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: LinearProgressIndicator(
                          value: (amountToKurus(tx.amount) / maxItem).clamp(0.0, 1.0),
                          minHeight: 7,
                          backgroundColor: palette.muted.withValues(alpha: 0.45),
                          valueColor: AlwaysStoppedAnimation<Color>(palette.accent),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      formatKurus(amountToKurus(tx.amount)),
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w800),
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
