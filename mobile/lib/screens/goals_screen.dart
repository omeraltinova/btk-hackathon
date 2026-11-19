// ignore_for_file: use_build_context_synchronously
import 'package:flutter/material.dart';

import '../core/api_service.dart';
import '../core/formatters.dart';
import '../core/models.dart';
import '../widgets/common.dart';
import '../widgets/ledger.dart';

class GoalsScreen extends StatefulWidget {
  const GoalsScreen({super.key, required this.api});
  final ApiService api;
  @override
  State<GoalsScreen> createState() => _GoalsScreenState();
}

class _GoalsScreenState extends State<GoalsScreen> {
  Future<_Data>? _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_Data> _load() async {
    final goals = await widget.api.goals();
    final summary = await widget.api.transactionSummary();
    return _Data(goals: goals, summary: summary);
  }

  void _reload() => setState(() => _future = _load());

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Column(children: [
        TabBar(
          tabs: [
            Tab(text: 'Hedefler'),
            Tab(text: 'Zarflar'),
          ],
        ),
        Expanded(
          child: FutureBuilder<_Data>(
            future: _future,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) return const LoadingView();
              if (snap.hasError) return const ErrorView(message: 'Hedefler yüklenemedi.');
              final d = snap.data!;
              return TabBarView(children: [
                _GoalsTab(api: widget.api, goals: d.goals, onReload: _reload),
                _EnvelopesTab(api: widget.api, summary: d.summary, onReload: _reload),
              ]);
            },
          ),
        ),
      ]),
    );
  }
}

class _Data {
  const _Data({required this.goals, required this.summary});
  final List<SavingGoal> goals;
  final TransactionSummary summary;
}

class _GoalsTab extends StatelessWidget {
  const _GoalsTab({required this.api, required this.goals, required this.onReload});
  final ApiService api;
  final List<SavingGoal> goals;
  final VoidCallback onReload;

  @override
  Widget build(BuildContext context) {
    return ListView(padding: const EdgeInsets.all(16), children: [
      FilledButton.icon(onPressed: () => _createSheet(context), icon: const Icon(Icons.add), label: const Text('Hedef oluştur')),
      const SizedBox(height: 16),
      if (goals.isEmpty) const EmptyView(title: 'Hedef yok', body: 'Tasarruf veya birikim hedefi aç.'),
      for (final g in goals)
        Card(
          child: ListTile(
            title: Text(g.title),
            subtitle: Text('${g.goalType} · ${formatTl(g.currentAmount)} / ${formatTl(g.targetAmount)} · ${g.status}'),
            trailing: PopupMenuButton<String>(
              onSelected: (v) async {
                if (v == 'pause') await api.updateGoal(g.id, {'status': 'paused'});
                if (v == 'resume') await api.updateGoal(g.id, {'status': 'active'});
                if (v == 'complete') await api.updateGoal(g.id, {'status': 'completed'});
                if (v == 'contribute' && context.mounted) await _contribute(context, g);
                if (v == 'delete') await api.deleteGoal(g.id);
                onReload();
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'resume', child: Text('Aktif et')),
                PopupMenuItem(value: 'pause', child: Text('Duraklat')),
                PopupMenuItem(value: 'complete', child: Text('Tamamlandı')),
                PopupMenuItem(value: 'contribute', child: Text('Katkı ekle')),
                PopupMenuItem(value: 'delete', child: Text('Sil')),
              ],
            ),
            onTap: () => _detail(context, g),
          ),
        ),
    ]);
  }

  Future<void> _detail(BuildContext context, SavingGoal g) async {
    final progress = await api.goalProgress(g.id);
    if (!context.mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(g.title, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          Text('İlerleme: %${progress.progressPercent} · Durum: ${progress.statusLabel}'),
          const SizedBox(height: 12),
          for (final t in progress.tactics) Text('• $t'),
          const SizedBox(height: 16),
        ]),
      ),
    );
  }

  Future<void> _contribute(BuildContext context, SavingGoal g) async {
    final amount = TextEditingController();
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom, left: 16, right: 16, top: 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('Katkı ekle'),
          const SizedBox(height: 12),
          TextField(controller: amount, decoration: const InputDecoration(labelText: 'Tutar')),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: () async {
              await api.updateGoal(g.id, {'contribution_amount': parseTlToBackend(amount.text)});
              if (ctx.mounted) Navigator.of(ctx).pop();
              onReload();
            },
            child: const Text('Ekle'),
          ),
        ]),
      ),
    );
  }

  Future<void> _createSheet(BuildContext context) async {
    final title = TextEditingController();
    final target = TextEditingController();
    final date = TextEditingController();
    bool accumulation = true;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom, left: 16, right: 16, top: 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('Hedef oluştur', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          const SizedBox(height: 16),
          SegmentedButton<bool>(
            segments: const [ButtonSegment(value: true, label: Text('Birikim')), ButtonSegment(value: false, label: Text('Tasarruf'))],
            selected: {accumulation},
            onSelectionChanged: (v) => accumulation = v.first,
          ),
          const SizedBox(height: 12),
          TextField(controller: title, decoration: const InputDecoration(labelText: 'Başlık')),
          const SizedBox(height: 12),
          TextField(controller: target, decoration: const InputDecoration(labelText: 'Hedef tutar')),
          const SizedBox(height: 12),
          TextField(controller: date, decoration: const InputDecoration(labelText: 'Hedef tarih (gg.aa.yyyy)', hintText: '31.12.2026')),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () async {
              List<String> parts = date.text.trim().split('.');
              DateTime targetDate = DateTime.now().add(const Duration(days: 90));
              if (parts.length == 3) targetDate = DateTime(int.parse(parts[2]), int.parse(parts[1]), int.parse(parts[0]));
              if (accumulation) {
                await api.createGoal({
                  'goal_type': 'accumulation',
                  'title': title.text.trim(),
                  'target_amount': parseTlToBackend(target.text),
                  'current_amount': '0.00',
                  'target_date': targetDate.toUtc().toIso8601String(),
                });
              } else {
                await api.createGoal({
                  'goal_type': 'expense_reduction',
                  'title': title.text.trim(),
                  'target_reduction_percent': 15,
                });
              }
              if (ctx.mounted) Navigator.of(ctx).pop();
              onReload();
            },
            child: const Text('Oluştur'),
          ),
        ]),
      ),
    );
  }
}

class _EnvelopesTab extends StatelessWidget {
  const _EnvelopesTab({required this.api, required this.summary, required this.onReload});
  final ApiService api;
  final TransactionSummary summary;
  final VoidCallback onReload;

  @override
  Widget build(BuildContext context) {
    return ListView(padding: const EdgeInsets.all(16), children: [
      FilledButton.icon(onPressed: () => _sheet(context), icon: const Icon(Icons.add), label: const Text('Zarf aç')),
      const SizedBox(height: 16),
      for (final e in summary.envelopes)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: EnvelopeCard(
            title: e.label,
            spent: formatTl(e.spent),
            budget: formatTl(e.budget),
            progress: double.tryParse(e.usedPercent ?? '0') != null ? double.tryParse(e.usedPercent!)! / 100 : 0,
          ),
        ),
      if (summary.envelopes.isEmpty) const EmptyView(title: 'Zarf yok', body: 'İlk zarfını aç.'),
    ]);
  }

  Future<void> _sheet(BuildContext context) async {
    final name = TextEditingController();
    final budget = TextEditingController();
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom, left: 16, right: 16, top: 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('Zarf aç'),
          const SizedBox(height: 12),
          TextField(controller: name, decoration: const InputDecoration(labelText: 'Zarf adı')),
          const SizedBox(height: 12),
          TextField(controller: budget, decoration: const InputDecoration(labelText: 'Aylık limit (örn. 5000,00)')),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: () async {
              await api.createEnvelope(name: name.text.trim(), budgetMonthly: parseTlToBackend(budget.text));
              if (ctx.mounted) Navigator.of(ctx).pop();
              onReload();
            },
            child: const Text('Aç'),
          ),
        ]),
      ),
    );
  }
}
