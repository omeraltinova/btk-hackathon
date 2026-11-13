import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api/api_exception.dart';
import '../../core/format/tl_format.dart';
import '../../core/theme/app_palette.dart';
import '../../models/category.dart';
import '../../models/subscription.dart';
import '../../models/transaction.dart';
import '../../state/app_state.dart';
import '../../widgets/charts.dart';
import '../../widgets/forms.dart';
import '../../widgets/ledger.dart';
import '../../widgets/transaction_edit_sheet.dart';

class IncomeExpenseScreen extends StatefulWidget {
  const IncomeExpenseScreen({super.key});

  @override
  State<IncomeExpenseScreen> createState() => _IncomeExpenseScreenState();
}

class _IncomeExpenseScreenState extends State<IncomeExpenseScreen> {
  bool _loading = true;
  String? _error;
  List<Transaction> _transactions = const [];
  List<Category> _categories = const [];
  List<Subscription> _subscriptions = const [];
  String _type = 'expense';
  String _preset = 'this_month';
  DateTime? _start;
  DateTime? _end;
  String? _selectedSubscriptionId;

  @override
  void initState() {
    super.initState();
    _applyPreset('this_month');
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final state = context.read<AppState>();
      try {
        await state.api.materializeRecurring();
      } catch (_) {
        // Non-fatal.
      }
      final txFuture = state.api.transactions(limit: 100);
      final categoriesFuture = state.api.categories();
      final subscriptionsFuture = state.api.subscriptions();
      final transactions = await txFuture;
      final categories = await categoriesFuture;
      final subscriptions = await subscriptionsFuture;
      if (!mounted) return;
      setState(() {
        _transactions = transactions;
        _categories = categories;
        _subscriptions = subscriptions;
        _selectedSubscriptionId ??= subscriptions.isEmpty
            ? null
            : subscriptions.first.id;
        _loading = false;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Gelir/gider detayları yüklenemedi, tekrar dener misin?';
        _loading = false;
      });
    }
  }

  void _applyPreset(String preset) {
    final now = TlFormat.nowIstanbul();
    setState(() {
      _preset = preset;
      switch (preset) {
        case 'this_month':
          _start = DateTime(now.year, now.month, 1);
          _end = now;
        case 'last_month':
          _start = DateTime(now.year, now.month - 1, 1);
          _end = DateTime(now.year, now.month, 0, 23, 59);
        case 'last_3':
          _start = DateTime(now.year, now.month - 2, 1);
          _end = now;
        default:
          _start = null;
          _end = null;
      }
    });
  }

  bool _inRange(Transaction transaction) {
    final parsed = TlFormat.parseDateTime(transaction.occurredAt);
    if (parsed == null) return false;
    final date = TlFormat.toIstanbul(parsed);
    if (_start != null) {
      final start = DateTime(_start!.year, _start!.month, _start!.day);
      if (date.isBefore(start)) return false;
    }
    if (_end != null) {
      final end = DateTime(_end!.year, _end!.month, _end!.day, 23, 59, 59);
      if (date.isAfter(end)) return false;
    }
    return true;
  }

  String _categoryName(String? id) {
    if (id == null) return 'Kategorisiz';
    return _categories
            .where((category) => category.id == id)
            .firstOrNull
            ?.name ??
        'Kategorisiz';
  }

  List<Transaction> get _filtered => _transactions
      .where(
        (transaction) => transaction.type == _type && _inRange(transaction),
      )
      .toList();

  String get _rangeLabel {
    if (_start == null && _end == null) return 'Tüm kayıtlar';
    final startText = _start == null
        ? 'Başlangıç yok'
        : TlFormat.date(TlFormat.toApiDate(_start!));
    final endText = _end == null
        ? 'bugün'
        : TlFormat.date(TlFormat.toApiDate(_end!));
    return '$startText - $endText';
  }

  Future<void> _edit(Transaction transaction) async {
    final updated = await showTransactionEditSheet(
      context,
      transaction: transaction,
      categories: _categories,
    );
    if (updated != null && mounted) {
      showAppSnack(context, 'İşlem güncellendi.');
      context.read<RefreshBus>().bump();
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Gelir / Gider'),
        actions: [
          IconButton(
            tooltip: 'Yenile',
            onPressed: _load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: LedgerBackground(
        child: _loading
            ? const LoadingBlock(label: 'Detay defteri açılıyor...')
            : _error != null
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: ErrorNote(_error!, onRetry: _load),
                ),
              )
            : RefreshIndicator(
                onRefresh: _load,
                color: palette.primary,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 30),
                  children: [
                    const StampLabel('Detay defteri', icon: Icons.swap_vert),
                    const SizedBox(height: 8),
                    Text(
                      'Gelir ve giderleri ayrı ayrı incele.',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 12),
                    SegmentedToggle(
                      options: const ['Giderler', 'Gelirler'],
                      value: _type == 'income' ? 'Gelirler' : 'Giderler',
                      onChanged: (value) => setState(
                        () =>
                            _type = value == 'Gelirler' ? 'income' : 'expense',
                      ),
                    ),
                    const SizedBox(height: 10),
                    _buildRangeControls(),
                    const SizedBox(height: 12),
                    _buildSummary(),
                    const SizedBox(height: 12),
                    _buildMonthlySplit(),
                    const SizedBox(height: 12),
                    _buildCategoryChart(),
                    const SizedBox(height: 12),
                    _buildRecordList(),
                    const SizedBox(height: 12),
                    _buildRecurringAnalysis(),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _buildRangeControls() {
    final palette = AppPalette.of(context);
    final presets = <(String, String)>[
      ('this_month', 'Bu ay'),
      ('last_month', 'Geçen ay'),
      ('last_3', 'Son 3 ay'),
      ('all', 'Tüm kayıtlar'),
    ];
    return LedgerSheet(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Tarih aralığı',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
              Text(_rangeLabel, style: Theme.of(context).textTheme.labelSmall),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: presets
                .map(
                  (preset) => ChoiceChip(
                    label: Text(preset.$2),
                    selected: _preset == preset.$1,
                    onSelected: (_) => _applyPreset(preset.$1),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: DateField(
                  value: _start,
                  label: 'Başlangıç',
                  onChanged: (value) => setState(() {
                    _start = value;
                    _preset = 'custom';
                  }),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: DateField(
                  value: _end,
                  label: 'Bitiş',
                  onChanged: (value) => setState(() {
                    _end = value;
                    _preset = 'custom';
                  }),
                ),
              ),
            ],
          ),
          if (_start != null && _end != null && _start!.isAfter(_end!))
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'Başlangıç tarihi, bitiş tarihinden sonra olamaz.',
                style: Theme.of(context).textTheme.labelSmall
                    ?.copyWith(color: palette.destructive),
              ),
            ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () => _applyPreset('all'),
              child: const Text('Temizle'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSummary() {
    final filtered = _filtered;
    final categoryCount = filtered.map((t) => t.categoryId).toSet().length;
    final total = filtered.fold<int>(
      0,
      (sum, transaction) => sum + TlFormat.parseKurus(transaction.amount),
    );
    final allTotal = _transactions
        .where((transaction) => transaction.type == _type)
        .fold<int>(
          0,
          (sum, transaction) => sum + TlFormat.parseKurus(transaction.amount),
        );
    final active = _subscriptions.where((s) => s.isActive).toList();
    final recurringIncome = active
        .where((s) => s.isIncome)
        .fold<double>(
          0,
          (sum, s) => sum + (double.tryParse(s.monthlyEquivalent) ?? 0),
        );
    final recurringExpense = active
        .where((s) => s.isExpense)
        .fold<double>(
          0,
          (sum, s) => sum + (double.tryParse(s.monthlyEquivalent) ?? 0),
        );
    return Row(
      children: [
        Expanded(
          child: EnvelopeCard(
            label: _type == 'income' ? 'Gelir toplamı' : 'Gider toplamı',
            value: TlFormat.moneyFromKurus(total),
            detail: '${filtered.length} kayıt · $categoryCount kategori',
            icon: _type == 'income' ? Icons.south_west : Icons.north_east,
            tone: _type == 'income'
                ? EnvelopeTone.savings
                : EnvelopeTone.accent,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: EnvelopeCard(
            label: 'Tüm kayıtlar',
            value: TlFormat.moneyFromKurus(allTotal),
            detail: 'Son 100 işlem içinde',
            icon: Icons.receipt_long_outlined,
            tone: EnvelopeTone.neutral,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: EnvelopeCard(
            label: 'Tekrarlayan net',
            value: TlFormat.moneyFromKurus(
              (recurringIncome - recurringExpense).round(),
            ),
            detail: 'Gelir ${TlFormat.moneyFromKurus(recurringIncome.round())}',
            icon: Icons.repeat,
            tone: EnvelopeTone.primary,
          ),
        ),
      ],
    );
  }

  Widget _buildMonthlySplit() {
    final palette = AppPalette.of(context);
    final now = TlFormat.nowIstanbul();
    final months = <DateTime>[];
    for (var i = 0; i < 6; i++) {
      months.add(DateTime(now.year, now.month - i, 1));
    }
    final rows = months.map((month) {
      final start = DateTime(month.year, month.month, 1);
      final end = DateTime(month.year, month.month + 1, 0, 23, 59);
      var income = 0;
      var expense = 0;
      for (final transaction in _transactions) {
        final parsed = TlFormat.parseDateTime(transaction.occurredAt);
        if (parsed == null) continue;
        final date = TlFormat.toIstanbul(parsed);
        if (date.isBefore(start) || date.isAfter(end)) continue;
        if (transaction.type == 'income') {
          income += TlFormat.parseKurus(transaction.amount);
        } else {
          expense += TlFormat.parseKurus(transaction.amount);
        }
      }
      return (month, income, expense);
    }).toList();
    return LedgerSheet(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionHeader(eyebrow: 'Aylık ayrım', title: 'Son 6 ay'),
          const SizedBox(height: 8),
          if (rows.every((row) => row.$2 == 0 && row.$3 == 0))
            Text(
              'Aylık ayrım için kayıt yok.',
              style: Theme.of(context).textTheme.bodySmall,
            )
          else
            ...rows.map(
              (row) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Column(
                  children: [
                    Row(
                      children: [
                        SizedBox(
                          width: 82,
                          child: Text(
                            TlFormat.monthYear(row.$1),
                            style: Theme.of(context).textTheme.labelSmall,
                          ),
                        ),
                        Expanded(
                          child: Text(
                            'Gelir ${TlFormat.moneyFromKurus(row.$2)}',
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(color: palette.savings),
                          ),
                        ),
                        Text(
                          'Gider ${TlFormat.moneyFromKurus(row.$3)}',
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(color: palette.warning),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    ComparisonBars(
                      leftLabel: 'Gelir',
                      leftValue: row.$2.toDouble(),
                      rightLabel: 'Gider',
                      rightValue: row.$3.toDouble(),
                      leftColor: palette.savings,
                      rightColor: palette.warning,
                      maxValue: [row.$2, row.$3]
                          .map((value) => value.toDouble())
                          .fold<double>(1, (a, b) => a > b ? a : b),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildCategoryChart() {
    final filtered = _filtered;
    final totals = <String, int>{};
    for (final transaction in filtered) {
      final name = _categoryName(transaction.categoryId);
      totals[name] =
          (totals[name] ?? 0) + TlFormat.parseKurus(transaction.amount);
    }
    final slices =
        totals.entries
            .map(
              (entry) => ChartSlice(
                label: entry.key,
                value: entry.value.toDouble(),
                formatted: TlFormat.moneyFromKurus(entry.value),
              ),
            )
            .toList()
          ..sort((a, b) => b.value.compareTo(a.value));
    return LedgerSheet(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(
            eyebrow: 'Kategori dağılımı',
            title: _type == 'income'
                ? 'Gelir kaynakları'
                : 'Gider kategorileri',
          ),
          const SizedBox(height: 6),
          DonutChart(
            slices: slices,
            centerLabel: _type == 'income' ? 'Toplam gelir' : 'Toplam gider',
            centerValue: TlFormat.moneyFromKurus(
              filtered.fold<int>(
                0,
                (sum, t) => sum + TlFormat.parseKurus(t.amount),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRecordList() {
    final palette = AppPalette.of(context);
    final filtered = _filtered;
    return LedgerSheet(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(
            eyebrow: 'Kayıtlar',
            title: _type == 'income' ? 'Gelir kayıtları' : 'Gider kayıtları',
            trailing: StatusPill(
              label: '${filtered.length}',
              color: palette.primary,
            ),
          ),
          const SizedBox(height: 6),
          if (filtered.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                'Kayıt yok.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            )
          else
            ...filtered.map(
              (transaction) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  children: [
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
                            '${_categoryName(transaction.categoryId)} · '
                            '${TlFormat.dateTime(transaction.occurredAt)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.labelSmall,
                          ),
                        ],
                      ),
                    ),
                    Text(
                      TlFormat.transactionAmount(
                        transaction.amount,
                        transaction.type,
                      ),
                      style: Theme.of(context).textTheme.labelLarge
                          ?.copyWith(fontSize: 12),
                    ),
                    IconButton(
                      tooltip: 'İşlemi düzenle',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _edit(transaction),
                      icon: const Icon(Icons.edit_outlined, size: 17),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildRecurringAnalysis() {
    final palette = AppPalette.of(context);
    final selected = _subscriptions
        .where((s) => s.id == _selectedSubscriptionId)
        .firstOrNull;
    final matched =
        selected == null
              ? <Transaction>[]
              : _transactions.where((transaction) {
                  if (transaction.type != selected.type) return false;
                  if (transaction.subscriptionId == selected.id) return true;
                  final merchant = TlFormat.trLower(transaction.merchant ?? '');
                  final name = TlFormat.trLower(
                    selected.merchant ?? selected.name,
                  );
                  final amountMatch =
                      TlFormat.parseKurus(transaction.amount) ==
                      TlFormat.parseKurus(selected.amount);
                  return (merchant.isNotEmpty &&
                          name.isNotEmpty &&
                          merchant.contains(name)) ||
                      amountMatch;
                }).toList()
          ..sort((a, b) => a.occurredAt.compareTo(b.occurredAt));
    final totalPaid = matched.fold<int>(
      0,
      (sum, transaction) => sum + TlFormat.parseKurus(transaction.amount),
    );
    String latestIncrease = 'Yok';
    if (matched.length >= 2) {
      final previous = TlFormat.parseKurus(matched[matched.length - 2].amount);
      final current = TlFormat.parseKurus(matched.last.amount);
      final delta = current - previous;
      latestIncrease = delta == 0
          ? 'Değişim yok'
          : '${delta > 0 ? '+' : ''}${TlFormat.moneyFromKurus(delta)}';
    }
    return LedgerSheet(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionHeader(
            eyebrow: 'Tekrarlayan analiz',
            title: 'Düzenli ödeme geçmişi',
          ),
          const SizedBox(height: 8),
          if (_subscriptions.isEmpty)
            Text(
              'Tekrarlayan kayıt yok.',
              style: Theme.of(context).textTheme.bodySmall,
            )
          else ...[
            SizedBox(
              height: 38,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _subscriptions.length,
                separatorBuilder: (_, _) => const SizedBox(width: 6),
                itemBuilder: (context, index) {
                  final subscription = _subscriptions[index];
                  return ChoiceChip(
                    label: Text(subscription.name),
                    selected: subscription.id == _selectedSubscriptionId,
                    onSelected: (_) => setState(
                      () => _selectedSubscriptionId = subscription.id,
                    ),
                  );
                },
              ),
            ),
            if (selected != null) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${selected.recurrenceLabel} · Aylık ${TlFormat.money(selected.monthlyEquivalent)}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                  StatusPill(
                    label: selected.isActive ? 'Aktif' : 'Pasif',
                    color: selected.isActive
                        ? palette.savings
                        : palette.mutedForeground,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _Metric(
                      label: 'Geçmiş toplam',
                      value: TlFormat.moneyFromKurus(totalPaid),
                    ),
                  ),
                  Expanded(
                    child: _Metric(
                      label: 'Eşleşen kayıt',
                      value: '${matched.length}',
                    ),
                  ),
                  Expanded(
                    child: _Metric(label: 'Son artış', value: latestIncrease),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (matched.isEmpty)
                Text(
                  'Bu tekrarlayan kayıt için geçmiş işlem eşleşmedi. Geçmiş kayıtlar eklendikçe burada görünür.',
                  style: Theme.of(context).textTheme.bodySmall,
                )
              else
                SimpleBarChart(
                  slices: matched
                      .map(
                        (transaction) => ChartSlice(
                          label: TlFormat.date(transaction.occurredAt)
                              .substring(0, 5),
                          value: (TlFormat.parseKurus(transaction.amount) / 100)
                              .toDouble(),
                          formatted: TlFormat.money(transaction.amount),
                        ),
                      )
                      .toList(),
                  height: 140,
                ),
            ],
          ],
        ],
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.labelSmall),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            style: Theme.of(context).textTheme.titleSmall
                ?.copyWith(color: palette.foreground, fontSize: 12.5),
          ),
        ),
      ],
    );
  }
}
