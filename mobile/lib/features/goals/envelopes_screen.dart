import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format/tr_format.dart';
import '../../core/theme/app_colors.dart';
import '../../data/api_client.dart';
import '../../data/models/transaction.dart';
import '../../data/repositories/core_repos.dart';
import '../../providers/data_providers.dart';
import '../../providers/providers.dart';
import '../../widgets/common.dart';

/// Zarflar: preset + custom monthly budget envelopes backed by
/// `categories.budget_monthly`. Create / update / delete.
class EnvelopesScreen extends ConsumerWidget {
  const EnvelopesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final LedgerPalette p = context.palette;
    final AsyncValue<TransactionSummary> summary = ref.watch(summaryProvider);

    return Scaffold(
      backgroundColor: p.background,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openEnvelopeDialog(context, ref),
        backgroundColor: p.primary,
        foregroundColor: p.onPrimary,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: p.border),
        ),
        icon: const Icon(Icons.add),
        label: const Text('Zarf aç'),
      ),
      body: RefreshIndicator(
        color: p.primary,
        backgroundColor: p.card,
        onRefresh: () async => bumpDataVersion(ref),
        child: summary.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (Object e, StackTrace st) => ErrorState(
            message: e is ApiException ? e.detail : 'Zarflar yüklenemedi.',
            onRetry: () => bumpDataVersion(ref),
          ),
          data: (TransactionSummary s) {
            final List<BudgetEnvelope> envelopes = s.envelopes;
            if (envelopes.isEmpty) {
              return EmptyState(
                icon: Icons.mail_outline,
                title: 'Henüz zarf yok',
                message: 'Market, Fatura, Okul gibi hazır zarflardan birine bütçe '
                    'atan veya kendi özel zarfını açabilirsin.',
                actionLabel: 'Zarf aç',
                onAction: () => _openEnvelopeDialog(context, ref),
              );
            }
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
              children: [
                Text(
                  'Aylık bütçeni zarflara böl; her zarfın kalanı ve güvenli günlük '
                  'harcaması burada görünür.',
                  style: TextStyle(fontSize: 12.5, color: p.mutedForeground, height: 1.4),
                ),
                const SizedBox(height: 14),
                for (final BudgetEnvelope env in envelopes)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _EnvelopeCard(envelope: env),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  Future<void> _openEnvelopeDialog(BuildContext context, WidgetRef ref,
      {BudgetEnvelope? existing}) async {
    final TextEditingController name = TextEditingController(text: existing?.label ?? '');
    final TextEditingController budget = TextEditingController(
      text: existing == null ? '' : TrFormat.amountInput(existing.budget),
    );
    final bool? saved = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: Text(existing == null ? 'Zarf aç' : 'Zarfi düzenle'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (existing == null)
              TextField(
                controller: name,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Zarf adı (örn. Market, Kumbara)',
                  prefixIcon: Icon(Icons.mail_outline, size: 20),
                ),
              )
            else
              InputDecorator(
                decoration: const InputDecoration(
                  labelText: 'Zarf',
                  prefixIcon: Icon(Icons.mail_outline, size: 20),
                ),
                child: Text(existing.label),
              ),
            const SizedBox(height: 12),
            TextField(
              controller: budget,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                labelText: 'Aylık bütçe',
                suffixText: '₺',
                hintText: '0,00',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Vazgeç')),
          FilledButton(
            onPressed: () {
              final String normalized = TrFormat.normalizeAmountInput(budget.text.trim());
              if (!TrFormat.isValidAmount(normalized)) return;
              Navigator.of(context).pop(true);
            },
            child: const Text('Kaydet'),
          ),
        ],
      ),
    );
    if (saved != true) return;

    final CategoryRepository repo = ref.read(categoryRepoProvider);
    final String normalized = TrFormat.normalizeAmountInput(budget.text.trim());
    try {
      if (existing == null) {
        await repo.createEnvelope(name.text.trim(), normalized);
      } else {
        await repo.updateEnvelope(existing.slug, normalized);
      }
      bumpDataVersion(ref);
      if (context.mounted) showToast(context, 'Zarf kaydedildi');
    } on ApiException catch (e) {
      if (context.mounted) showToast(context, e.detail, error: true);
    }
  }
}

class _EnvelopeCard extends ConsumerWidget {
  const _EnvelopeCard({required this.envelope});

  final BudgetEnvelope envelope;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final LedgerPalette p = context.palette;
    final Color statusColor = switch (envelope.status) {
      'over' => p.destructive,
      'watch' => p.accent,
      _ => p.primary,
    };
    final double usedPercent = TrFormat.percentValue(envelope.usedPercent).clamp(0, 130);

    return HardShadowCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            envelope.label,
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                              color: p.foreground,
                            ),
                          ),
                        ),
                        if (envelope.isSavingsGoal) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: p.accent.withValues(alpha: 0.3),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              'Birikim',
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                                color: p.onAccent,
                              ),
                            ),
                          ),
                        ],
                        if (envelope.isCustom) ...[
                          const SizedBox(width: 4),
                          Text(
                            'özel',
                            style: TextStyle(fontSize: 10, color: p.mutedForeground),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      envelope.status == 'over'
                          ? '${TrFormat.money(envelope.spent)} harcandı, zarf doldu'
                          : '${TrFormat.money(envelope.remaining)} kaldı',
                      style: TextStyle(fontSize: 12, color: p.mutedForeground),
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                icon: Icon(Icons.more_vert, size: 20, color: p.mutedForeground),
                onSelected: (String action) async {
                  if (action == 'edit') {
                    await _showEditDialog(context, ref);
                  } else if (action == 'delete') {
                    await _confirmDelete(context, ref);
                  }
                },
                itemBuilder: (BuildContext context) => const [
                  PopupMenuItem(value: 'edit', child: Text('Bütçeyi değiştir')),
                  PopupMenuItem(value: 'delete', child: Text('Zarfi sil')),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: usedPercent / 100,
              minHeight: 9,
              backgroundColor: p.input.withValues(alpha: 0.5),
              color: statusColor,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${TrFormat.moneyPlain(envelope.spent)} / ${TrFormat.moneyPlain(envelope.budget)} ₺',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: p.foreground,
                ),
              ),
              Text(
                'Günde ${TrFormat.moneyPlain(envelope.safeDailyAmount)} ₺ güvenli',
                style: TextStyle(fontSize: 11.5, color: p.mutedForeground),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _showEditDialog(BuildContext context, WidgetRef ref) async {
    final TextEditingController budget = TextEditingController(
      text: TrFormat.amountInput(envelope.budget),
    );
    final bool? saved = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: Text('${envelope.label} bütçesi'),
        content: TextField(
          controller: budget,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Aylık bütçe',
            suffixText: '₺',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Vazgeç')),
          FilledButton(
            onPressed: () {
              final String n = TrFormat.normalizeAmountInput(budget.text.trim());
              if (TrFormat.isValidAmount(n)) Navigator.of(context).pop(true);
            },
            child: const Text('Kaydet'),
          ),
        ],
      ),
    );
    if (saved != true) return;
    try {
      await ref.read(categoryRepoProvider).updateEnvelope(
            envelope.slug,
            TrFormat.normalizeAmountInput(budget.text.trim()),
          );
      bumpDataVersion(ref);
      if (context.mounted) showToast(context, 'Zarf güncellendi');
    } on ApiException catch (e) {
      if (context.mounted) showToast(context, e.detail, error: true);
    }
  }

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('Zarfi sil'),
        content: Text(
          '${envelope.label} zarfı listeden kaldırılacak. Mevcut gelir/gider '
          'kayıtların silinmez. Devam edelim mi?',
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
      await ref.read(categoryRepoProvider).deleteEnvelope(envelope.slug);
      bumpDataVersion(ref);
      if (context.mounted) showToast(context, 'Zarf silindi');
    } on ApiException catch (e) {
      if (context.mounted) showToast(context, e.detail, error: true);
    }
  }
}
