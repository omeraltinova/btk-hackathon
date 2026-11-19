import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/api_service.dart';
import '../core/app_state.dart';
import '../core/auth_store.dart';
import '../core/content.dart';
import '../core/formatters.dart';
import '../core/models.dart';
import '../widgets/common.dart';
import '../widgets/ledger.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key, required this.api});
  final ApiService api;
  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  Future<_Data>? _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_Data> _load() async {
    await widget.api.materializeRecurring();
    final summary = await widget.api.transactionSummary();
    final txs = await widget.api.transactions(limit: 30);
    final subs = await widget.api.subscriptions();
    final goals = await widget.api.goals(status: 'active');
    final insights = await widget.api.insights();
    return _Data(summary: summary, txs: txs, subs: subs, goals: goals, insights: insights);
  }

  void _reload() => setState(() => _future = _load());

  @override
  Widget build(BuildContext context) {
    final kid = context.watch<AuthStore>().isKid;
    return FutureBuilder<_Data>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) return const LoadingView(message: 'Bütçe verileri yükleniyor…');
        if (snap.hasError) {
          return ErrorView(message: 'Bütçe verileri yüklenemedi, biraz sonra tekrar dener misin?', onRetry: _reload);
        }
        final d = snap.data!;
        final s = d.summary;
        final isEmpty = d.txs.isEmpty && s.income == '0.00' && s.expense == '0.00';
        return centeredColumn(
          RefreshIndicator(
            onRefresh: () async => _reload(),
            child: ListView(padding: const EdgeInsets.all(16), children: [
              LedgerSheet(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  StampChip(label: kid ? 'Kumbaram' : 'Panel'),
                  const SizedBox(height: 10),
                  Text(kid ? 'Cüzdanım' : 'Merhaba 🍀', style: Theme.of(context).textTheme.headlineSmall),
                  const SizedBox(height: 6),
                  Text('Bakiye: ${formatTl(s.balance)}', style: Theme.of(context).textTheme.titleLarge),
                  Text('Gelir: ${formatTl(s.income)} · Gider: ${formatTl(s.expense)}'),
                  if (s.riskyCategoryName != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text('Kritik kategori: ${s.riskyCategoryName}')),
                ]),
              ),
              const SizedBox(height: 16),
              _InsightBanner(items: d.insights, onRefresh: () async {
                await widget.api.refreshInsights();
                _reload();
              }, onDismiss: (id) async {
                await widget.api.dismissInsight(id);
                _reload();
              }),
              if (isEmpty) const EmptyView(title: 'Veri yüklemeye başla', body: 'İlk işlemini ekle, koçun sana özetlesin.'),
              const SizedBox(height: 16),
              SectionTitle(title: kid ? 'Son hareketler' : 'Son işlemler'),
              if (d.txs.isEmpty)
                const EmptyView(title: 'Henüz işlem yok', body: 'İşlemler sekmesinden ilk kaydını ekle.')
              else
                for (final tx in d.txs.take(5))
                  ListTile(
                    leading: Icon(tx.type == 'income' ? Icons.arrow_downward : Icons.arrow_upward),
                    title: Text(tx.merchant ?? tx.description ?? 'İşlem'),
                    subtitle: Text(formatDateTr(tx.occurredAt)),
                    trailing: Text(formatTl(tx.amount)),
                  ),
              const SizedBox(height: 16),
              SectionTitle(title: 'Dağılım'),
              _Donut(totals: s.categoryTotals),
              if (!kid) ...[
                const SizedBox(height: 16),
                SectionTitle(title: 'Hedefler'),
                if (d.goals.isEmpty) const EmptyView(title: 'Hedef yok', body: 'Hedefler sekmesinden birikim hedefi aç.'),
                for (final g in d.goals.take(3))
                  ListTile(title: Text(g.title), subtitle: Text('${formatTl(g.currentAmount)} / ${formatTl(g.targetAmount)}')),
                const SizedBox(height: 16),
                SectionTitle(title: 'Zarflar'),
                if (s.envelopes.isEmpty) const EmptyView(title: 'Zarf yok', body: 'Hedefler sekmesinden zarf aç.'),
                for (final e in s.envelopes.take(3))
                  EnvelopeCard(
                    title: e.label,
                    spent: formatTl(e.spent),
                    budget: formatTl(e.budget),
                    progress: double.tryParse(e.usedPercent ?? '0') != null ? (double.tryParse(e.usedPercent!)! / 100) : 0,
                  ),
              ] else ...[
                const SizedBox(height: 16),
                SectionTitle(title: 'Rozetlerim'),
                Wrap(spacing: 8, children: [for (final b in kidBadges) Chip(label: Text(b))]),
              ],
              if (!kid && !context.read<AppState>().tourSeen) ...[
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  onPressed: () => _showTour(context),
                  icon: const Icon(Icons.tour),
                  label: const Text('Kısa tur'),
                ),
              ],
            ]),
          ),
        );
      },
    );
  }

  void _showTour(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      builder: (_) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Hoş geldin!', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          const Text('Panel özetini gösterir. İşlemler sekmesinden gider ekle, fişi fotoğrafla, Koç ile sohbet et.'),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () async {
              await context.read<AppState>().setTourSeen(true);
              if (context.mounted) Navigator.of(context).pop();
            },
            child: const Text('Anladım'),
          ),
        ]),
      ),
    );
  }
}

class _Data {
  const _Data({required this.summary, required this.txs, required this.subs, required this.goals, required this.insights});
  final TransactionSummary summary;
  final List<Transaction> txs;
  final List<Subscription> subs;
  final List<SavingGoal> goals;
  final List<ProactiveInsight> insights;
}

class SectionTitle extends StatelessWidget {
  const SectionTitle({super.key, required this.title});
  final String title;
  @override
  Widget build(BuildContext context) {
    return Text(title.toUpperCase(), style: Theme.of(context).textTheme.labelLarge?.copyWith(letterSpacing: 2));
  }
}

class _InsightBanner extends StatelessWidget {
  const _InsightBanner({required this.items, required this.onRefresh, required this.onDismiss});
  final List<ProactiveInsight> items;
  final VoidCallback onRefresh;
  final Future<void> Function(String id) onDismiss;
  @override
  Widget build(BuildContext context) {
    return ReceiptTape(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text('Koç notu', style: Theme.of(context).textTheme.titleMedium),
          const Spacer(),
          IconButton(onPressed: onRefresh, icon: const Icon(Icons.refresh), tooltip: 'Yenile'),
        ]),
        if (items.isEmpty) const Text('Şu an not yok.'),
        for (final ins in items.take(3))
          ListTile(
            title: Text(ins.title),
            subtitle: Text(ins.content),
            trailing: IconButton(icon: const Icon(Icons.close), onPressed: () => onDismiss(ins.id)),
          ),
      ]),
    );
  }
}

class _Donut extends StatelessWidget {
  const _Donut({required this.totals});
  final List<CategoryTotal> totals;
  @override
  Widget build(BuildContext context) {
    if (totals.isEmpty) return const SizedBox(height: 120, child: EmptyView(title: 'Dağılım yok', body: 'Kategori bazında grafik burada.'));
    final spots = totals.map((t) => PieChartSectionData(value: double.tryParse(t.amount) ?? 0, title: '')).toList();
    return Row(children: [
      SizedBox(width: 140, height: 140, child: PieChart(PieChartData(sections: spots, sectionsSpace: 2, centerSpaceRadius: 42))),
      const SizedBox(width: 16),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [for (final t in totals.take(4)) Text('${t.categoryName}: ${formatTl(t.amount)}')])),
    ]);
  }
}
