import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:cuzdan_kocu/core/models/misc_models.dart';
import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/core/widgets/app_page_scaffold.dart';
import 'package:cuzdan_kocu/core/widgets/feedback.dart';
import 'package:cuzdan_kocu/core/widgets/ledger_sheet.dart';
import 'package:cuzdan_kocu/core/widgets/receipt_tape.dart';
import 'package:cuzdan_kocu/core/widgets/state_views.dart';
import 'package:cuzdan_kocu/features/account/application/memory_controller.dart';
import 'package:cuzdan_kocu/features/account/presentation/account_format.dart';
import 'package:cuzdan_kocu/features/account/presentation/account_widgets.dart';
import 'package:cuzdan_kocu/features/account/presentation/memory_entry_card.dart';

/// "Koç hafızası": what the coach has stored for the visible profile. Entries can be deleted.
class MemoryScreen extends ConsumerStatefulWidget {
  const MemoryScreen({super.key});

  @override
  ConsumerState<MemoryScreen> createState() => _MemoryScreenState();
}

class _MemoryScreenState extends ConsumerState<MemoryScreen> {
  String? _deletingKey;

  Future<void> _reload() async {
    await ref.refresh(memoryProvider.future).catchError((Object _) => const <MemoryEntry>[]);
  }

  Future<void> _delete(MemoryEntry entry) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Hafıza kaydı silinsin mi?',
      message: 'Koç bu bilgiyi bundan sonra hatırlamaz.',
      confirmLabel: 'Sil',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    setState(() => _deletingKey = entry.key);
    try {
      await ref.read(memoryProvider.notifier).remove(entry.key);
      if (mounted) showAppMessage(context, 'Hafıza kaydı silindi.');
    } on Object catch (error) {
      if (mounted) {
        showAppMessage(context, errorMessage(error, 'Hafıza kaydı silinemedi.'), isError: true);
      }
    } finally {
      if (mounted) setState(() => _deletingKey = null);
    }
  }

  List<Widget> _buildEntries(AsyncValue<List<MemoryEntry>> memory) {
    final entries = memory.value;
    if (entries == null) {
      final error = memory.error;
      if (error != null) {
        return <Widget>[
          ErrorState(
            message: errorMessage(error, 'Hafıza kayıtları yüklenemedi.'),
            onRetry: () => ref.invalidate(memoryProvider),
          ),
        ];
      }
      return const <Widget>[_MemoryLoading()];
    }
    if (entries.isEmpty) return const <Widget>[_MemoryEmpty()];
    return <Widget>[
      for (final entry in entries) ...<Widget>[
        MemoryEntryCard(
          entry: entry,
          isDeleting: _deletingKey == entry.key,
          onDelete: () => _delete(entry),
        ),
        const SizedBox(height: 12),
      ],
    ];
  }

  @override
  Widget build(BuildContext context) {
    final memory = ref.watch(memoryProvider);
    return AppPageScaffold(
      title: 'Koç hafızası',
      body: RefreshIndicator(
        onRefresh: _reload,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: <Widget>[
            const _MemoryIntro(),
            const SizedBox(height: 16),
            ..._buildEntries(memory),
          ],
        ),
      ),
    );
  }
}

class _MemoryIntro extends StatelessWidget {
  const _MemoryIntro();

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    return LedgerSheet(
      padding: accountLedgerPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'KOÇ HAFIZASI',
            style: textTheme.labelSmall?.copyWith(color: palette.mutedForeground),
          ),
          const SizedBox(height: 8),
          Text('Koç senin için neleri hatırlıyor?', style: textTheme.headlineSmall),
          const SizedBox(height: 8),
          Text(
            'Cüzdan Koçu, senin onayınla bazı bilgileri kalıcı olarak saklayabilir — örneğin bir '
            'tasarruf hedefi veya tercih ettiğin kategori. Aşağıdaki listede aktif profilin tüm '
            'kayıtları var; istediğini silebilirsin.',
            style: textTheme.bodyMedium?.copyWith(color: palette.mutedForeground),
          ),
        ],
      ),
    );
  }
}

class _MemoryLoading extends StatelessWidget {
  const _MemoryLoading();

  @override
  Widget build(BuildContext context) {
    return ReceiptTape(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      child: Row(
        children: <Widget>[
          const AccountButtonSpinner(),
          const SizedBox(width: 12),
          Text('Hafıza yükleniyor...', style: Theme.of(context).textTheme.bodyMedium),
        ],
      ),
    );
  }
}

class _MemoryEmpty extends StatelessWidget {
  const _MemoryEmpty();

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    return ReceiptTape(
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 28),
      child: Column(
        children: <Widget>[
          Icon(Icons.psychology_outlined, size: 30, color: palette.primary),
          const SizedBox(height: 12),
          Text('Henüz kayıt yok', textAlign: TextAlign.center, style: textTheme.headlineSmall),
          const SizedBox(height: 8),
          Text(
            'Koçla bir hedef ya da tercih paylaştığında burada görünür. Veriler yalnızca senin '
            'profiline aittir; aile içinde paylaşılmaz.',
            textAlign: TextAlign.center,
            style: textTheme.bodyMedium?.copyWith(color: palette.mutedForeground),
          ),
        ],
      ),
    );
  }
}
