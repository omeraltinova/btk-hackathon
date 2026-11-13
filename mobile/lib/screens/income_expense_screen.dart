import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/api_client.dart';
import '../core/auth_store.dart';
import '../core/formatters.dart';
import '../core/models.dart';
import '../widgets/common.dart';
import 'shell.dart';

/// Income vs expense deep-dive: range picker, month table, category pie,
/// transaction list, subscription analysis.
/// Web parity: `IncomeExpenseClient`.
class IncomeExpenseScreen extends StatefulWidget {
  const IncomeExpenseScreen({super.key});

  @override
  State<IncomeExpenseScreen> createState() => _IncomeExpenseScreenState();
}

class _IncomeExpenseScreenState extends State<IncomeExpenseScreen> {
  bool _loading = true;
  String? _error;
  List<Transaction> _transactions = [];
  List<Category> _categories = [];
  List<Subscription> _subscriptions = [];
  String _type = 'expense';
  DateTime? _start;
  DateTime? _end;
  String? _selectedSubId;
  int _revision = -1;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final revision = context.watch<AuthStore>().profileRevision;
    if (revision != _revision) {
      _revision = revision;
      final now = DateTime.now();
      _start = DateTime(now.year, now.month, 1);
      _end = now;
      WidgetsBinding.instance.addPostFrameCallback((_) => _load());
    }
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    final auth = context.read<AuthStore>();
    try {
      try {
        await auth.api.materializeRecurring();
      } catch (_) {}
      final results = await Future.wait<dynamic>([
        auth.guard(() => auth.api.transactions(limit: 100)),
        auth.guard(() => auth.api.categories()),
        auth.guard(() => auth.api.subscriptions()),
      ]);
      if (!mounted) return;
      setState(() {
        _transactions = results[0] as List<Transaction>;
        _categories = results[1] as List<Category>;
        _subscriptions = results[2] as List<Subscription>;
        _loading = false;
      });
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    }
  }

  List<Transaction> get _filtered {
    return _transactions.where((tx) {
      if (tx.type != _type) return false;
      DateTime occurred;
      try {
        occurred = DateTime.parse(tx.occurredAt).toLocal();
      } catch (_) {
        return true;
      }
      if (_start != null &&
          occurred.isBefore(
              DateTime(_start!.year, _start!.month, _start!.day))) {
        return false;
      }
      if (_end != null &&
          occurred.isAfter(DateTime(_end!.year, _end!.month, _end!.day,
              23, 59, 59))) {
        return false;
      }
      return true;
    }).toList();
  }

  String _categoryName(String? id) {
    if (id == null) return 'Kategorisiz';
    for (final category in _categories) {
      if (category.id == id) return category.name;
    }
    return 'Kategorisiz';
  }

  void _preset(String name) {
    final now = DateTime.now();
    setState(() {
      switch (name) {
        case 'month':
          _start = DateTime(now.year, now.month, 1);
          _end = now;
        case 'last':
          final first = DateTime(now.year, now.month - 1, 1);
          _start = first;
          _end = DateTime(now.year, now.month, 1)
              .subtract(const Duration(days: 1));
        case 'quarter':
          _start = DateTime(now.year, now.month - 3, now.day);
          _end = now;
        case 'all':
          _start = null;
          _end = null;
      }
    });
  }

  Future<void> _pickDate(bool isStart) async {
    final picked = await showDatePicker(
      context: context,
      initialDate:
          (isStart ? _start : _end) ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      helpText: isStart ? 'Başlangıç' : 'Bitiş',
    );
    if (picked == null) return;
    setState(() {
      if (isStart) {
        _start = picked;
        if (_end != null && _end!.isBefore(picked)) _end = picked;
      } else {
        _end = picked;
        if (_start != null && _start!.isAfter(picked)) {
          _start = picked;
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Scaffold(
        appBar: const CkAppBar(title: 'Gelir/Gider'),
        body: const LoadingView(label: 'Veriler yükleniyor…'),
      );
    }
    if (_error != null) {
      return Scaffold(
        appBar: const CkAppBar(title: 'Gelir/Gider'),
        body: ErrorView(message: _error!, onRetry: _load),
      );
    }
    final filtered = _filtered;
    var rangeTotal = 0;
    final categorySums = <String, int>{};
    for (final tx in filtered) {
      final value = amountToKurus(tx.amount);
      rangeTotal += value;
      final key = _categoryName(tx.categoryId);
      categorySums[key] = (categorySums[key] ?? 0) + value;
    }
    var allTotal = 0;
    for (final tx in _transactions) {
      if (tx.type == _type) allTotal += amountToKurus(tx.amount);
    }
    var recurringNet = 0;
    for (final sub in _subscriptions) {
      if (!sub.isActive || sub.type != _type) continue;
      recurringNet += amountToKurus(sub.monthlyEquivalent);
    }
    final ranked = categorySums.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return Scaffold(
      appBar: const CkAppBar(title: 'Gelir/Gider'),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(
                    value: 'expense', label: Text('Gider')),
                ButtonSegment(
                    value: 'income', label: Text('Gelir')),
              ],
              selected: {_type},
              onSelectionChanged: (values) =>
                  setState(() => _type = values.first),
            ),
            const SizedBox(height: 12),
            LedgerCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SectionTitle(
                      eyebrow: 'Tarih aralığı',
                      title: 'Hangi döneme bakalım?'),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => _pickDate(true),
                          child: Text(_start == null
                              ? 'Başlangıç'
                              : formatPickedDate(_start!)),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => _pickDate(false),
                          child: Text(_end == null
                              ? 'Bitiş'
                              : formatPickedDate(_end!)),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    children: [
                      ActionChip(
                          label: const Text('Bu ay'),
                          onPressed: () => _preset('month')),
                      ActionChip(
                          label: const Text('Geçen ay'),
                          onPressed: () => _preset('last')),
                      ActionChip(
                          label: const Text('Son 3 ay'),
                          onPressed: () => _preset('quarter')),
                      ActionChip(
                          label: const Text('Tüm kayıtlar'),
                          onPressed: () => _preset('all')),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 1.5,
              children: [
                StatTile(
                  label: 'Aralık toplamı',
                  value: formatKurus(rangeTotal),
                  icon: Icons.summarize_outlined,
                  accent: true,
                ),
                StatTile(
                  label: 'Son 100 kayıtta toplam',
                  value: formatKurus(allTotal),
                  icon: Icons.history,
                ),
                StatTile(
                  label: 'Kategori sayısı',
                  value: '${categorySums.length}',
                  icon: Icons.category_outlined,
                ),
                StatTile(
                  label: 'Tekrarlayan (aylık)',
                  value: formatKurus(recurringNet),
                  icon: Icons.autorenew,
                ),
              ],
            ),
            const SizedBox(height: 12),
            _MonthTable(transactions: _transactions, type: _type),
            const SizedBox(height: 12),
            if (ranked.isNotEmpty)
              _CategoryPie(
                ranked: ranked,
                total: rangeTotal,
              ),
            const SizedBox(height: 12),
            SectionTitle(
              eyebrow: _type == 'expense' ? 'Giderler' : 'Gelirler',
              title: '${filtered.length} işlem',
            ),
            const SizedBox(height: 8),
            if (filtered.isEmpty)
              const EmptyView(
                icon: Icons.search_off_outlined,
                title: 'Bu aralıkta kayıt yok',
                body: 'Tarih aralığını genişletmeyi dene.',
              )
            else
              for (final tx in filtered.take(60))
                Card(
                  margin: const EdgeInsets.only(bottom: 6),
                  child: ListTile(
                    dense: true,
                    title: Text(
                      tx.merchant ??
                          tx.description ??
                          (_type == 'income' ? 'Gelir' : 'Gider'),
                      style: const TextStyle(
                          fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                        '${_categoryName(tx.categoryId)} · ${formatDateTR(tx.occurredAt)}'),
                    trailing: MoneyText(tx.amount,
                        type: tx.type,
                        signed: true,
                        style: const TextStyle(
                            fontWeight: FontWeight.w800)),
                  ),
                ),
            const SizedBox(height: 12),
            _SubscriptionAnalysis(
              subscriptions:
                  _subscriptions.where((s) => s.type == _type).toList(),
              transactions: _transactions,
              selectedId: _selectedSubId,
              onSelect: (id) =>
                  setState(() => _selectedSubId = id),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}

class _MonthTable extends StatelessWidget {
  const _MonthTable({required this.transactions, required this.type});

  final List<Transaction> transactions;
  final String type;

  @override
  Widget build(BuildContext context) {
    // Last ≤6 months present in data.
    final buckets = <String, int>{};
    final order = <String>[];
    for (final tx in transactions) {
      if (tx.type != type) continue;
      DateTime occurred;
      try {
        occurred = DateTime.parse(tx.occurredAt).toLocal();
      } catch (_) {
        continue;
      }
      final key =
          '${occurred.year}-${occurred.month.toString().padLeft(2, '0')}';
      if (!buckets.containsKey(key)) order.add(key);
      buckets[key] = (buckets[key] ?? 0) + amountToKurus(tx.amount);
    }
    order.sort((a, b) => b.compareTo(a));
    final months = order.take(6).toList();
    if (months.isEmpty) return const SizedBox.shrink();
    const monthNames = [
      '',
      'Oca',
      'Şub',
      'Mar',
      'Nis',
      'May',
      'Haz',
      'Tem',
      'Ağu',
      'Eyl',
      'Eki',
      'Kas',
      'Ara'
    ];
    return LedgerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionTitle(
              eyebrow: 'Aylık tablo', title: 'Son 6 ay'),
          const SizedBox(height: 8),
          for (final key in months)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  SizedBox(
                    width: 72,
                    child: Text(
                      '${monthNames[int.parse(key.split('-')[1])]} ${key.split('-')[0]}',
                      style:
                          const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  Expanded(
                    child: RoundedProgressBar(
                      value: buckets[key]! /
                          (buckets.values
                                  .reduce((a, b) => a > b ? a : b)
                                  .toDouble()),
                      height: 8,
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 110,
                    child: Text(
                      formatKurus(buckets[key]!),
                      textAlign: TextAlign.end,
                      style: const TextStyle(
                          fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _CategoryPie extends StatelessWidget {
  const _CategoryPie({required this.ranked, required this.total});

  final List<MapEntry<String, int>> ranked;
  final int total;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final palette = [
      scheme.primary,
      scheme.tertiary,
      scheme.secondary,
      Colors.teal,
      Colors.orange,
      Colors.purple,
      Colors.blue,
      Colors.pink,
    ];
    final top = ranked.take(8).toList();
    return LedgerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionTitle(
              eyebrow: 'Kategoriler', title: 'Dağılım ve sıralama'),
          const SizedBox(height: 12),
          SizedBox(
            height: 180,
            child: PieChart(
              PieChartData(
                centerSpaceRadius: 48,
                sectionsSpace: 2,
                sections: [
                  for (var i = 0; i < top.length; i++)
                    PieChartSectionData(
                      value: top[i].value.toDouble(),
                      color: palette[i % palette.length],
                      radius: 58,
                      showTitle: false,
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < top.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                      color: palette[i % palette.length],
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: Text(top[i].key)),
                  Text(
                    '${formatKurus(top[i].value)} · %${total > 0 ? ((top[i].value / total) * 100).toStringAsFixed(1).replaceAll('.', ',') : '0'}',
                    style: const TextStyle(
                        fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _SubscriptionAnalysis extends StatelessWidget {
  const _SubscriptionAnalysis({
    required this.subscriptions,
    required this.transactions,
    required this.selectedId,
    required this.onSelect,
  });

  final List<Subscription> subscriptions;
  final List<Transaction> transactions;
  final String? selectedId;
  final void Function(String?) onSelect;

  @override
  Widget build(BuildContext context) {
    if (subscriptions.isEmpty) return const SizedBox.shrink();
    final selected = subscriptions
        .where((s) => s.id == selectedId)
        .firstOrNull;
    final history = selected == null
        ? <Transaction>[]
        : transactions
            .where((t) =>
                t.subscriptionId == selected.id ||
                ((t.merchant ?? '').toLowerCase().contains(
                    selected.name.toLowerCase())))
            .toList()
      ..sort((a, b) => b.occurredAt.compareTo(a.occurredAt));
    var paidTotal = 0;
    for (final tx in history) {
      paidTotal += amountToKurus(tx.amount);
    }
    String? increaseBadge;
    if (history.length >= 2) {
      final last = amountToKurus(history[0].amount);
      final prev = amountToKurus(history[1].amount);
      if (last > prev) {
        increaseBadge =
            'Son artış: +${formatKurus(last - prev)}';
      }
    }
    return LedgerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionTitle(
              eyebrow: 'Abonelik analizi',
              title: 'Ödeme geçmişi detayı'),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            initialValue: selectedId,
            decoration: const InputDecoration(
                labelText: 'Abonelik seç'),
            items: [
              for (final sub in subscriptions)
                DropdownMenuItem(
                  value: sub.id,
                  child: Text(sub.name),
                ),
            ],
            onChanged: onSelect,
          ),
          if (selected != null) ...[
            const SizedBox(height: 8),
            Text(
                'Toplam ödenen: ${formatKurus(paidTotal)} · ${history.length} ödeme'),
            if (increaseBadge != null)
              Text(increaseBadge,
                  style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color:
                          Theme.of(context).colorScheme.error)),
            const SizedBox(height: 6),
            for (final tx in history.take(8))
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(tx.merchant ?? 'Ödeme'),
                subtitle: Text(formatDateTR(tx.occurredAt)),
                trailing: MoneyText(tx.amount,
                    type: tx.type,
                    signed: true,
                    style: const TextStyle(
                        fontWeight: FontWeight.w700)),
              ),
          ],
        ],
      ),
    );
  }
}
