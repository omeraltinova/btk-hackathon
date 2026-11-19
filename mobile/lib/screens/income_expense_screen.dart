import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../core/api_service.dart';
import '../core/formatters.dart';
import '../core/models.dart';
import '../widgets/common.dart';

class IncomeExpenseScreen extends StatefulWidget {
  const IncomeExpenseScreen({super.key, required this.api});
  final ApiService api;
  @override
  State<IncomeExpenseScreen> createState() => _IncomeExpenseScreenState();
}

class _IncomeExpenseScreenState extends State<IncomeExpenseScreen> {
  Future<_Data>? _future;
  String _range = 'month';

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_Data> _load() async {
    await widget.api.materializeRecurring();
    final txs = await widget.api.transactions(limit: 100);
    final cats = await widget.api.categories();
    final subs = await widget.api.subscriptions();
    return _Data(txs: txs, cats: cats, subs: subs);
  }

  void _reload() => setState(() => _future = _load());

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_Data>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) return const LoadingView();
        if (snap.hasError) return const ErrorView(message: 'Gelir/gider detayları yüklenemedi.');
        final d = snap.data!;
        final filtered = _filter(d.txs);
        final income = filtered.where((e) => e.type == 'income').fold<double>(0, (a, e) => a + (double.tryParse(e.amount) ?? 0));
        final expense = filtered.where((e) => e.type == 'expense').fold<double>(0, (a, e) => a + (double.tryParse(e.amount) ?? 0));
        return RefreshIndicator(
          onRefresh: () async => _reload(),
          child: ListView(padding: const EdgeInsets.all(16), children: [
            Text('Gelir/Gider', style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 8),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'month', label: Text('Bu ay')),
                ButtonSegment(value: 'last', label: Text('Geçen ay')),
                ButtonSegment(value: '3m', label: Text('Son 3 ay')),
                ButtonSegment(value: 'all', label: Text('Tümü')),
              ],
              selected: {_range},
              onSelectionChanged: (v) => setState(() => _range = v.first),
            ),
            const SizedBox(height: 16),
            Row(children: [
              Expanded(child: ListTile(title: Text('Gelir: ${formatTl(income.toStringAsFixed(2))}'))),
              Expanded(child: ListTile(title: Text('Gider: ${formatTl(expense.toStringAsFixed(2))}'))),
            ]),
            const SizedBox(height: 16),
            Text('Kategori dağılımı', style: Theme.of(context).textTheme.titleMedium),
            _Pie(txs: filtered),
            const SizedBox(height: 16),
            Text('Kayıtlar', style: Theme.of(context).textTheme.titleMedium),
            if (filtered.isEmpty) const EmptyView(title: 'Kayıt yok', body: 'Bu aralıkta işlem yok.'),
            for (final tx in filtered.take(40))
              ListTile(
                title: Text(tx.merchant ?? tx.description ?? 'Kayıt'),
                subtitle: Text(formatDateTr(tx.occurredAt)),
                trailing: Text(formatTl(tx.amount)),
              ),
            const SizedBox(height: 16),
            Text('Tekrarlayan ödeme geçmişi', style: Theme.of(context).textTheme.titleMedium),
            for (final s in d.subs)
              ListTile(
                title: Text(s.name),
                subtitle: Text('Aylık eşdeğer: ${formatTl(s.monthlyEquivalent)}'),
                trailing: Text(s.isActive ? 'Aktif' : 'Pasif'),
              ),
            const SizedBox(height: 16),
            Text('Gelecek ay tahmini: aktif tekrarlayanların yaklaşık aylık etkisi (kesinleşmiş borç değildir).'),
          ]),
        );
      },
    );
  }

  List<Transaction> _filter(List<Transaction> txs) {
    final now = DateTime.now().toLocal();
    if (_range == 'all') return txs;
    switch (_range) {
      case 'month':
        return txs.where((e) {
          final dt = DateTime.tryParse(e.occurredAt)?.toLocal();
          return dt != null && dt.year == now.year && dt.month == now.month;
        }).toList();
      case 'last':
        final prev = DateTime(now.year, now.month - 1);
        return txs.where((e) {
          final dt = DateTime.tryParse(e.occurredAt)?.toLocal();
          return dt != null && dt.year == prev.year && dt.month == prev.month;
        }).toList();
      case '3m':
        final since = now.subtract(const Duration(days: 90));
        return txs.where((e) {
          final dt = DateTime.tryParse(e.occurredAt)?.toLocal();
          return dt != null && dt.isAfter(since);
        }).toList();
      default:
        return txs;
    }
  }
}

class _Data {
  const _Data({required this.txs, required this.cats, required this.subs});
  final List<Transaction> txs;
  final List<Category> cats;
  final List<Subscription> subs;
}

class _Pie extends StatelessWidget {
  const _Pie({required this.txs});
  final List<Transaction> txs;
  @override
  Widget build(BuildContext context) {
    final map = <String, double>{};
    for (final tx in txs.where((e) => e.type == 'expense')) {
      final k = tx.merchant ?? tx.description ?? 'Diğer';
      map[k] = (map[k] ?? 0) + (double.tryParse(tx.amount) ?? 0);
    }
    if (map.isEmpty) return const SizedBox(height: 120, child: EmptyView(title: 'Dağılım yok', body: 'Gider kaydı yok.'));
    final entries = map.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final sections = entries.take(5).map((e) => PieChartSectionData(value: e.value, title: '')).toList();
    return Row(children: [
      SizedBox(width: 140, height: 140, child: PieChart(PieChartData(sections: sections, centerSpaceRadius: 42))),
      const SizedBox(width: 16),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [for (final e in entries.take(5)) Text('${e.key}: ${formatTl(e.value.toStringAsFixed(2))}')])),
    ]);
  }
}
