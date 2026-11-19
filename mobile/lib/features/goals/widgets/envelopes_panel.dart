import 'package:cuzdan_kocu/core/network/api_error.dart';
import 'package:cuzdan_kocu/core/theme/app_colors.dart';
import 'package:cuzdan_kocu/core/utils/format.dart';
import 'package:cuzdan_kocu/core/utils/money_input.dart';
import 'package:cuzdan_kocu/core/widgets/app_toast.dart';
import 'package:cuzdan_kocu/core/widgets/ledger_surfaces.dart';
import 'package:cuzdan_kocu/models/finance_models.dart';
import 'package:cuzdan_kocu/state/goals_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

const List<String> _presetEnvelopeNames = <String>[
  'Market',
  'Fatura',
  'Okul',
  'Ulaşım',
  'Harçlık',
  'Birikim',
];

/// Envelope Budget management panel (`/goals?sekme=zarflar`) matching `EnvelopeBudgetClient.tsx`.
class EnvelopesPanel extends ConsumerStatefulWidget {
  const EnvelopesPanel({super.key, this.initialSlug});

  final String? initialSlug;

  @override
  ConsumerState<EnvelopesPanel> createState() => _EnvelopesPanelState();
}

class _EnvelopesPanelState extends ConsumerState<EnvelopesPanel> {
  final _newNameCtrl = TextEditingController();
  final _newBudgetCtrl = TextEditingController();
  final _editBudgetCtrl = TextEditingController();

  String? _selectedSlug;
  String? _createError;
  String? _editError;

  @override
  void initState() {
    super.initState();
    _selectedSlug = widget.initialSlug;
  }

  @override
  void didUpdateWidget(covariant EnvelopesPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialSlug != null &&
        widget.initialSlug != oldWidget.initialSlug) {
      _selectedSlug = widget.initialSlug;
    }
  }

  @override
  void dispose() {
    _newNameCtrl.dispose();
    _newBudgetCtrl.dispose();
    _editBudgetCtrl.dispose();
    super.dispose();
  }

  void _syncEditField(TransactionBudgetEnvelope? env) {
    if (env == null) return;
    final formatted = amountInput(env.budget);
    if (_editBudgetCtrl.text.isEmpty) {
      _editBudgetCtrl.text = formatted;
    }
  }

  void _selectEnvelope(TransactionBudgetEnvelope env) {
    setState(() {
      _selectedSlug = env.slug;
      _editBudgetCtrl.text = amountInput(env.budget);
      _editError = null;
    });
  }

  Future<void> _createEnvelope() async {
    final name = _newNameCtrl.text.trim();
    if (name.length < 2) {
      setState(() => _createError = 'Zarf adını en az 2 karakter yazar mısın?');
      return;
    }
    final normalized = normalizeAmountInput(_newBudgetCtrl.text);
    if (!isValidAmount(normalized) || amountToKurus(normalized) <= 0) {
      setState(
        () => _createError =
            "Yeni zarf limitini 1250,50 biçiminde ve 0'dan büyük girer misin?",
      );
      return;
    }

    setState(() => _createError = null);
    try {
      final slug = await ref
          .read(goalsProvider.notifier)
          .createEnvelope(name: name, budgetMonthly: normalized);
      _newNameCtrl.clear();
      _newBudgetCtrl.clear();
      if (slug != null && mounted) {
        setState(() {
          _selectedSlug = slug;
          _editBudgetCtrl.text = amountInput(normalized);
        });
      }
      if (mounted) showAppToast(context, 'Zarf eklendi.');
    } on ApiError catch (err) {
      setState(() => _createError = err.detail);
    } catch (_) {
      setState(() => _createError = 'Zarf eklenemedi, tekrar dener misin?');
    }
  }

  Future<void> _updateEnvelope(TransactionBudgetEnvelope env) async {
    final normalized = normalizeAmountInput(_editBudgetCtrl.text);
    if (!isValidAmount(normalized)) {
      setState(
        () => _editError = 'Zarf limitini 1250,50 biçiminde girer misin?',
      );
      return;
    }
    setState(() => _editError = null);
    try {
      await ref
          .read(goalsProvider.notifier)
          .updateEnvelopeBudget(slug: env.slug, budgetMonthly: normalized);
      if (mounted) showAppToast(context, 'Zarf limiti güncellendi.');
    } on ApiError catch (err) {
      setState(() => _editError = err.detail);
    } catch (_) {
      setState(
        () => _editError = 'Zarf limiti güncellenemedi, tekrar dener misin?',
      );
    }
  }

  Future<void> _deleteEnvelope(TransactionBudgetEnvelope env) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Zarfı sil'),
        content: Text(
          '${env.label} silinsin mi? Zarf listeden kaldırılır; mevcut gelir/gider kayıtların silinmez.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: ctx.colors.destructive,
              foregroundColor: ctx.colors.destructiveForeground,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Zarfı sil'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _editError = null);
    try {
      await ref.read(goalsProvider.notifier).deleteEnvelope(env.slug);
      setState(() {
        _selectedSlug = null;
        _editBudgetCtrl.clear();
      });
      if (mounted) showAppToast(context, 'Zarf listeden kaldırıldı.');
    } on ApiError catch (err) {
      setState(() => _editError = err.detail);
    } catch (_) {
      setState(() => _editError = 'Zarf silinemedi, tekrar dener misin?');
    }
  }

  @override
  Widget build(BuildContext context) {
    final goalsState = ref.watch(goalsProvider);
    final c = context.colors;
    final envelopes = goalsState.activeOrderedEnvelopes;
    final summary = goalsState.summary;

    final selected = envelopes.isEmpty
        ? null
        : envelopes.firstWhere(
            (e) => e.slug == _selectedSlug,
            orElse: () => envelopes.first,
          );
    _syncEditField(selected);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // 3 Summary Cards
        Row(
          children: <Widget>[
            Expanded(
              child: CashEnvelopeCard(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Toplam limit',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 4),
                    MoneyText(
                      formatKurus(amountToKurus(summary?.budgetedMonth ?? '0')),
                      style: Theme.of(context).textTheme.titleSmall
                          ?.copyWith(fontWeight: FontWeight.w900),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: CashEnvelopeCard(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text('Kalan', style: Theme.of(context).textTheme.bodySmall),
                    const SizedBox(height: 4),
                    MoneyText(
                      formatKurus(
                        amountToKurus(summary?.remainingBudget ?? '0'),
                      ),
                      style: Theme.of(context).textTheme.titleSmall
                          ?.copyWith(fontWeight: FontWeight.w900),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: CashEnvelopeCard(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Açık zarf',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${envelopes.length}',
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w900),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        // Create Envelope Form
        LedgerSheet(
          padding: const EdgeInsets.fromLTRB(32, 18, 18, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              const StampLabel(text: 'Yeni zarf ekle', rotate: false),
              const SizedBox(height: 10),
              Text(
                'Harcama zarfı oluştur',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 4),
              Text(
                'Zarf adını ve aylık limitini yaz. Hazır zarflardan birinin adını kullanırsan o zarfın limiti açılır; farklı ad yazarsan özel zarf oluşturulur. Aynı kategoride gider eklediğinde zarfın harcanan tutarı otomatik güncellenir.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 34,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _presetEnvelopeNames.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 6),
                  itemBuilder: (ctx, i) {
                    final preset = _presetEnvelopeNames[i];
                    return ActionChip(
                      visualDensity: VisualDensity.compact,
                      label: Text(preset),
                      onPressed: () => _newNameCtrl.text = preset,
                    );
                  },
                ),
              ),
              const SizedBox(height: 10),
              if (_createError != null) ...<Widget>[
                ErrorCallout(message: _createError!),
                const SizedBox(height: 10),
              ],
              Row(
                children: <Widget>[
                  Expanded(
                    flex: 3,
                    child: TextField(
                      controller: _newNameCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Zarf adı',
                        hintText: 'Örn. Evcil hayvan',
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: TextField(
                      controller: _newBudgetCtrl,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Aylık limit',
                        hintText: '2500,00',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: goalsState.isSaving ? null : _createEnvelope,
                icon: const Icon(LucideIcons.piggyBank, size: 17),
                label: const Text('Zarf ekle'),
              ),
            ],
          ),
        ),
        if (selected != null) ...<Widget>[
          const SizedBox(height: 14),
          // Edit / Delete Selected Envelope
          ReceiptTapeCard(
            serrated: false,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  'Mevcut zarfı düzenle',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 10),
                if (_editError != null) ...<Widget>[
                  ErrorCallout(message: _editError!),
                  const SizedBox(height: 10),
                ],
                Row(
                  children: <Widget>[
                    Expanded(
                      flex: 3,
                      child: DropdownButtonFormField<String>(
                        initialValue: selected.slug,
                        decoration: const InputDecoration(labelText: 'Zarf'),
                        items: envelopes
                            .map(
                              (e) => DropdownMenuItem<String>(
                                value: e.slug,
                                child: Text(e.label),
                              ),
                            )
                            .toList(),
                        onChanged: (slug) {
                          if (slug == null) return;
                          final found = envelopes
                              .where((e) => e.slug == slug)
                              .firstOrNull;
                          if (found != null) _selectEnvelope(found);
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: TextField(
                        controller: _editBudgetCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Yeni limit',
                          hintText: '2500,00',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: FilledButton(
                        onPressed: goalsState.isSaving
                            ? null
                            : () => _updateEnvelope(selected),
                        child: Text(
                          amountToKurus(selected.budget) <= 0
                              ? 'Zarfı aç'
                              : 'Limiti güncelle',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        foregroundColor: c.destructive,
                      ),
                      onPressed:
                          goalsState.isSaving ||
                              amountToKurus(selected.budget) <= 0
                          ? null
                          : () => _deleteEnvelope(selected),
                      icon: const Icon(LucideIcons.trash2, size: 16),
                      label: const Text('Zarfı sil'),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Silmek zarfı listeden kaldırır; mevcut gelir/gider kayıtların silinmez. Aynı adla yeniden limit verirsen zarf tekrar oluşturulur.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 16),
        Text('MEVCUT ZARFLAR', style: Theme.of(context).textTheme.labelSmall),
        Text('Takip listesi', style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 4),
        Text(
          'Limitini değiştirmek için zarfı seç; yeni zarf eklemek için üstteki formu kullan.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 12),
        if (goalsState.isLoading && envelopes.isEmpty)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (envelopes.isEmpty)
          LedgerCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Henüz zarf görünmüyor.',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  'Kategori bütçeleri oluşunca zarf listesi burada görünecek.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          )
        else
          for (final env in envelopes) ...<Widget>[
            _EnvelopeDetailRow(
              envelope: env,
              isSelected: selected?.slug == env.slug,
              onTap: () => _selectEnvelope(env),
            ),
            const SizedBox(height: 10),
          ],
      ],
    );
  }
}

class _EnvelopeDetailRow extends StatelessWidget {
  const _EnvelopeDetailRow({
    required this.envelope,
    required this.isSelected,
    required this.onTap,
  });

  final TransactionBudgetEnvelope envelope;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final budget = amountToKurus(envelope.budget);
    final spent = amountToKurus(envelope.spent);
    final remaining = amountToKurus(envelope.remaining);
    final safeDaily = amountToKurus(envelope.safeDailyAmount);
    final progress = budget > 0 ? (spent / budget).clamp(0.0, 1.0) : 0.0;

    final (statusLabel, statusColor) = budget <= 0
        ? ('Kapalı', c.mutedForeground)
        : envelope.isSavingsGoal
        ? ('Birikim', c.primary)
        : switch (envelope.status) {
            'over' => ('Aşıldı', c.destructive),
            'watch' => ('Dikkat', c.accentForeground),
            _ => ('Rahat', c.primary),
          };

    final detailNote = budget <= 0
        ? 'Bu zarf görünür listede değil. Yeni limit verirsen tekrar oluşturulur.'
        : envelope.isSavingsGoal
        ? 'Bu zarf harcama uyarısı değil; ay içindeki birikim hedefini görünür tutar.'
        : switch (envelope.status) {
            'over' => 'Bu zarf aylık sınırı geçti. Yeni gider eklemeden önce son kayıtları kontrol etmek iyi olur.',
            'watch' => 'Bu zarf sınıra yaklaştı. Ay sonuna kadar güvenli günlük tutarı referans alabilirsin.',
            _ => 'Bu zarf şu an rahat görünüyor. Kalan tutar ay sonuna kadar kullanılabilir.',
          };

    return LedgerCard(
      onTap: onTap,
      borderColor: isSelected ? c.primary : c.border,
      backgroundColor: isSelected ? c.primary.withValues(alpha: 0.06) : c.card,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              ActiveBadge(
                text: statusLabel,
                backgroundColor: statusColor.withValues(alpha: 0.14),
                foregroundColor: statusColor,
                borderColor: statusColor.withValues(alpha: 0.4),
              ),
              if (isSelected) ...<Widget>[
                const SizedBox(width: 6),
                const ActiveBadge(text: 'Seçili'),
              ],
              const Spacer(),
              Text(
                budget <= 0
                    ? 'Limit bekliyor'
                    : 'Ay sonuna ${envelope.daysLeftInMonth} gün',
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(fontSize: 11.5),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(envelope.label, style: Theme.of(context).textTheme.titleMedium),
          Text(
            '${envelope.categoryName} kategorisi · ${envelope.usedPercent != null ? '${formatPlainPercentTR(envelope.usedPercent)} kullanıldı' : 'Limit yok'}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 7,
              backgroundColor: c.muted,
              valueColor: AlwaysStoppedAnimation<Color>(
                envelope.status == 'over' ? c.destructive : c.primary,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Expanded(
                child: _EnvStat(label: 'Limit', value: formatKurus(budget)),
              ),
              Expanded(
                child: _EnvStat(
                  label: envelope.isSavingsGoal ? 'Biriken' : 'Harcanan',
                  value: formatKurus(spent),
                ),
              ),
              Expanded(
                child: _EnvStat(
                  label: 'Kalan',
                  value: formatKurus(remaining),
                  color: remaining < 0 ? c.destructive : null,
                ),
              ),
              Expanded(
                child: _EnvStat(
                  label: envelope.isSavingsGoal
                      ? 'Günlük hedef'
                      : 'Güvenli günlük',
                  value: formatKurus(safeDaily),
                ),
              ),
            ],
          ),
          if (isSelected) ...<Widget>[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: c.muted.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                detailNote,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _EnvStat extends StatelessWidget {
  const _EnvStat({required this.label, required this.value, this.color});
  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(fontSize: 10.5),
        ),
        MoneyText(
          value,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            fontWeight: FontWeight.w800,
            fontSize: 12,
            color: color ?? context.colors.foreground,
          ),
        ),
      ],
    );
  }
}
