import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format/tr_format.dart';
import '../../core/theme/app_colors.dart';
import '../../data/api_client.dart';
import '../../data/models/transaction.dart';
import '../../providers/data_providers.dart';
import '../../providers/providers.dart';
import '../../widgets/common.dart';
import 'transaction_form_sheet.dart';
import 'transaction_tile.dart';

/// İşlemler: one-off transactions + recurring payments in one screen,
/// with search and type filters (mirrors the web "İşlemler" view).
class TransactionsScreen extends ConsumerStatefulWidget {
  const TransactionsScreen({super.key});

  @override
  ConsumerState<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends ConsumerState<TransactionsScreen> {
  String _query = '';
  String _typeFilter = 'all'; // all | income | expense

  Future<void> _confirmDelete(Transaction t) async {
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('İşlemi sil'),
        content: Text(
          '${t.merchant ?? 'Bu işlem'} (${TrFormat.transactionAmount(t.amount, t.type.name)}) '
          'kalıcı olarak silinecek. Devam edelim mi?',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Vazgeç')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: context.palette.destructive),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Sil'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(transactionRepoProvider).delete(t.id);
      bumpDataVersion(ref);
      if (mounted) showToast(context, 'İşlem silindi');
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.detail, error: true);
    }
  }

  void _openEdit(Transaction t) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => TransactionFormSheet(existing: t),
    );
  }

  void _openAdd() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const TransactionFormSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final LedgerPalette p = context.palette;
    final AsyncValue<List<Transaction>> transactions = ref.watch(transactionsProvider);
    final Map<String, String> categoryNames = {
      for (final Category c in (ref.watch(categoriesProvider).valueOrNull ?? const <Category>[]))
        c.id: c.name,
    };

    return Scaffold(
      backgroundColor: p.background,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openAdd,
        backgroundColor: p.primary,
        foregroundColor: p.onPrimary,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: p.border),
        ),
        icon: const Icon(Icons.add),
        label: const Text('İşlem ekle'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    onChanged: (String v) => setState(() => _query = v.toLowerCase()),
                    decoration: const InputDecoration(
                      hintText: 'Satıcı veya not ara…',
                      prefixIcon: Icon(Icons.search, size: 20),
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'all', label: Text('Tümü')),
                    ButtonSegment(value: 'income', label: Text('Gelir')),
                    ButtonSegment(value: 'expense', label: Text('Gider')),
                  ],
                  selected: {_typeFilter},
                  showSelectedIcon: false,
                  style: const ButtonStyle(visualDensity: VisualDensity.compact),
                  onSelectionChanged: (Set<String> s) => setState(() => _typeFilter = s.first),
                ),
              ],
            ),
          ),
          Expanded(
            child: transactions.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (Object e, StackTrace st) => ErrorState(
                message: e is ApiException ? e.detail : 'İşlemler yüklenemedi.',
                onRetry: () => bumpDataVersion(ref),
              ),
              data: (List<Transaction> list) {
                final List<Transaction> filtered = list.where((Transaction t) {
                  if (_typeFilter != 'all' && t.type.name != _typeFilter) return false;
                  if (_query.isEmpty) return true;
                  final String hay = '${t.merchant ?? ''} ${t.description ?? ''}'.toLowerCase();
                  return hay.contains(_query);
                }).toList();
                if (filtered.isEmpty) {
                  return EmptyState(
                    icon: Icons.receipt_long_outlined,
                    title: 'Henüz işlem yok',
                    message: 'İlk gelir veya giderini ekleyerek başla; '
                        'koçun paneli hemen dolmaya başlar.',
                    actionLabel: 'İşlem ekle',
                    onAction: _openAdd,
                  );
                }
                return RefreshIndicator(
                  color: p.primary,
                  backgroundColor: p.card,
                  onRefresh: () async => bumpDataVersion(ref),
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
                    itemCount: filtered.length,
                    itemBuilder: (BuildContext context, int index) {
                      final Transaction t = filtered[index];
                      return HardShadowCard(
                        padding: EdgeInsets.zero,
                        shadowColor: p.border,
                        child: TransactionTile(
                          transaction: t,
                          categoryName:
                              t.categoryId == null ? null : categoryNames[t.categoryId],
                          showDate: true,
                          onEdit: () => _openEdit(t),
                          onDelete: () => _confirmDelete(t),
                        ),
                      );
                    },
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
