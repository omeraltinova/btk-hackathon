// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';

import '../core/api_service.dart';
import '../core/formatters.dart';
import '../core/models.dart';
import '../widgets/common.dart';
import '../widgets/ledger.dart';
import '../widgets/receipt_uploader.dart';

class TransactionsScreen extends StatefulWidget {
  const TransactionsScreen({super.key, required this.api});
  final ApiService api;
  @override
  State<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends State<TransactionsScreen> {
  Future<_Data>? _future;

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
    return DefaultTabController(
      length: 3,
      child: Column(children: [
        const TabBar(tabs: [Tab(text: 'Tek seferlik'), Tab(text: 'Tekrarlayan'), Tab(text: 'Fiş')]),
        Expanded(
          child: FutureBuilder<_Data>(
            future: _future,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) return const LoadingView();
              if (snap.hasError) return const ErrorView(message: 'İşlemler yüklenemedi.');
              final d = snap.data!;
              return TabBarView(children: [
                _OneTimeView(api: widget.api, data: d, onReload: _reload),
                _RecurringView(api: widget.api, data: d, onReload: _reload),
                _ReceiptView(api: widget.api, data: d, onReload: _reload),
              ]);
            },
          ),
        ),
      ]),
    );
  }
}

class _Data {
  const _Data({required this.txs, required this.cats, required this.subs});
  final List<Transaction> txs;
  final List<Category> cats;
  final List<Subscription> subs;
}

class _OneTimeView extends StatelessWidget {
  const _OneTimeView({required this.api, required this.data, required this.onReload});
  final ApiService api;
  final _Data data;
  final VoidCallback onReload;

  @override
  Widget build(BuildContext context) {
    return ListView(padding: const EdgeInsets.all(16), children: [
      FilledButton.icon(
        onPressed: () => _editSheet(context, null),
        icon: const Icon(Icons.add),
        label: const Text('İşlem ekle'),
      ),
      const SizedBox(height: 16),
      if (data.txs.isEmpty) const EmptyView(title: 'İşlem yok', body: 'İlk işlemini ekle.'),
      for (final tx in data.txs.take(30))
        ListTile(
          leading: Icon(tx.type == 'income' ? Icons.arrow_downward : Icons.arrow_upward),
          title: Text(tx.merchant ?? tx.description ?? 'İşlem'),
          subtitle: Text('${formatDateTr(tx.occurredAt)} · ${tx.source}'),
          trailing: Text(formatTl(tx.amount)),
          onTap: () => _editSheet(context, tx),
          onLongPress: () async {
            final ok = await showDialog<bool>(context: context, builder: (_) => AlertDialog(title: const Text('İşlem silinsin mi?'), actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Vazgeç')), FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Sil'))]));
            if (ok == true) {
              await api.deleteTransaction(tx.id);
              onReload();
            }
          },
        ),
    ]);
  }

  Future<void> _editSheet(BuildContext context, Transaction? tx) async {
    final amount = TextEditingController(text: tx?.amount ?? '');
    final desc = TextEditingController(text: tx?.description ?? '');
    final merchant = TextEditingController(text: tx?.merchant ?? '');
    final occurred = TextEditingController(text: tx == null ? '' : formatDateTr(tx.occurredAt));
    bool isIncome = tx?.type == 'income';
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom, left: 16, right: 16, top: 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(tx == null ? 'İşlem ekle' : 'İşlemi düzenle', style: Theme.of(ctx).textTheme.titleLarge),
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            value: isIncome ? 'income' : 'expense',
            decoration: const InputDecoration(labelText: 'Tür'),
            items: const [DropdownMenuItem(value: 'income', child: Text('Gelir')), DropdownMenuItem(value: 'expense', child: Text('Gider'))],
            onChanged: (v) => isIncome = v == 'income',
          ),
          const SizedBox(height: 12),
          TextField(controller: amount, decoration: const InputDecoration(labelText: 'Tutar (örn. 1250,50)'), keyboardType: const TextInputType.numberWithOptions(decimal: true)),
          const SizedBox(height: 12),
          TextField(controller: merchant, decoration: const InputDecoration(labelText: 'Satıcı')),
          const SizedBox(height: 12),
          TextField(controller: desc, decoration: const InputDecoration(labelText: 'Açıklama')),
          const SizedBox(height: 12),
          TextField(controller: occurred, decoration: const InputDecoration(labelText: 'Tarih (gg.aa.yyyy)', hintText: 'Varsayılan bugün')),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () async {
              final backendAmount = parseTlToBackend(amount.text);
              DateTime dt = DateTime.now().toLocal();
              final parts = occurred.text.trim().split('.');
              if (parts.length == 3) {
                dt = DateTime(int.parse(parts[2]), int.parse(parts[1]), int.parse(parts[0]));
              }
              final body = <String, dynamic>{
                'amount': backendAmount,
                'type': isIncome ? 'income' : 'expense',
                'description': desc.text.trim().isEmpty ? null : desc.text.trim(),
                'merchant': merchant.text.trim().isEmpty ? null : merchant.text.trim(),
                'occurred_at': dt.toUtc().toIso8601String(),
              };
              if (tx == null) {
                await api.createTransaction(body);
              } else {
                await api.updateTransaction(tx.id, body);
              }
              if (ctx.mounted) Navigator.of(ctx).pop();
              onReload();
            },
            child: const Text('Kaydet'),
          ),
        ]),
      ),
    );
  }
}

class _RecurringView extends StatelessWidget {
  const _RecurringView({required this.api, required this.data, required this.onReload});
  final ApiService api;
  final _Data data;
  final VoidCallback onReload;

  @override
  Widget build(BuildContext context) {
    return ListView(padding: const EdgeInsets.all(16), children: [
      FilledButton.icon(
        onPressed: () => _sheet(context, null),
        icon: const Icon(Icons.add),
        label: const Text('Tekrarlayan ekle'),
      ),
      const SizedBox(height: 16),
      if (data.subs.isEmpty) const EmptyView(title: 'Tekrarlayan yok', body: 'Abonelik veya düzenli ödeme ekle.'),
      for (final s in data.subs)
        ListTile(
          title: Text(s.name),
          subtitle: Text('${s.recurrenceLabel} · ${formatTl(s.amount)} · ${s.isActive ? 'Aktif' : 'Pasif'}'),
          trailing: IconButton(
            icon: const Icon(Icons.delete),
            onPressed: () async {
              await api.deleteSubscription(s.id);
              onReload();
            },
          ),
          onTap: () => _sheet(context, s),
        ),
    ]);
  }

  Future<void> _sheet(BuildContext context, Subscription? existing) async {
    final name = TextEditingController(text: existing?.name ?? '');
    final amount = TextEditingController(text: existing?.amount ?? '');
    String cycle = existing?.billingCycle ?? 'monthly';
    bool active = existing?.isActive ?? true;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom, left: 16, right: 16, top: 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(existing == null ? 'Tekrarlayan ekle' : 'Tekrarlayan düzenle', style: Theme.of(ctx).textTheme.titleLarge),
          const SizedBox(height: 16),
          TextField(controller: name, decoration: const InputDecoration(labelText: 'Ad')),
          const SizedBox(height: 12),
          TextField(controller: amount, decoration: const InputDecoration(labelText: 'Tutar'), keyboardType: const TextInputType.numberWithOptions(decimal: true)),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            value: cycle,
            decoration: const InputDecoration(labelText: 'Döngü'),
            items: const [
              DropdownMenuItem(value: 'weekly', child: Text('Haftalık')),
              DropdownMenuItem(value: 'monthly', child: Text('Aylık')),
              DropdownMenuItem(value: 'yearly', child: Text('Yıllık')),
              DropdownMenuItem(value: 'custom', child: Text('Özel')),
            ],
            onChanged: (v) => cycle = v ?? 'monthly',
          ),
          SwitchListTile(value: active, title: const Text('Aktif'), onChanged: (v) => active = v),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () async {
              final body = <String, dynamic>{
                'name': name.text.trim(),
                'amount': parseTlToBackend(amount.text),
                'type': 'expense',
                'billing_cycle': cycle,
                'is_active': active,
              };
              if (existing == null) {
                await api.createSubscription(body);
              } else {
                await api.updateSubscription(existing.id, body);
              }
              if (ctx.mounted) Navigator.of(ctx).pop();
              onReload();
            },
            child: const Text('Kaydet'),
          ),
        ]),
      ),
    );
  }
}

class _ReceiptView extends StatelessWidget {
  const _ReceiptView({required this.api, required this.data, required this.onReload});
  final ApiService api;
  final _Data data;
  final VoidCallback onReload;
  @override
  Widget build(BuildContext context) {
    return ListView(padding: const EdgeInsets.all(16), children: [
      LedgerSheet(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const StampChip(label: 'Fiş'),
          const SizedBox(height: 12),
          Text('Fiş tara', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 6),
          const Text('Fotoğrafla veya galeriden seç; onayla, işleme yazılsın.'),
          const SizedBox(height: 16),
          ReceiptUploader(api: api, categories: data.cats, onConfirmed: onReload),
        ]),
      ),
    ]);
  }
}
