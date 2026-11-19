import 'package:cuzdan_kocu/core/network/api_error.dart';
import 'package:cuzdan_kocu/core/theme/app_colors.dart';
import 'package:cuzdan_kocu/core/utils/format.dart';
import 'package:cuzdan_kocu/core/widgets/app_toast.dart';
import 'package:cuzdan_kocu/core/widgets/ledger_surfaces.dart';
import 'package:cuzdan_kocu/models/family_models.dart';
import 'package:cuzdan_kocu/state/family_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

const Map<String, String> familyAgeStatusLabels = <String, String>{
  'minor': '18 yaş altı',
  'adult': 'Yetişkin',
};

const Map<String, String> familyFinanceLevelLabels = <String, String>{
  'child': 'Çocuk koç dili',
  'beginner': 'Başlangıç',
  'intermediate': 'Orta',
  'advanced': 'İleri',
};

String formatMemberAgeText(int? age, String? ageStatus) {
  if (age == null) return 'Doğum tarihi yok';
  final status = ageStatus != null
      ? (familyAgeStatusLabels[ageStatus] ?? 'Statü hesaplanıyor')
      : 'Statü hesaplanıyor';
  return '$age yaş / $status';
}

/// Bottom sheet for editing or removing a child profile (`PATCH`/`DELETE /api/family/children/{id}`).
class ChildProfileSheet extends ConsumerStatefulWidget {
  const ChildProfileSheet({super.key, required this.child});

  final FamilyMemberModel child;

  @override
  ConsumerState<ChildProfileSheet> createState() => _ChildProfileSheetState();
}

class _ChildProfileSheetState extends ConsumerState<ChildProfileSheet> {
  late final TextEditingController _nameCtrl;
  late String _birthDate;
  late String _financeLevel;
  bool _isSaving = false;
  bool _isRemoving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.child.name);
    _birthDate = widget.child.birthDate ?? '';
    _financeLevel =
        familyFinanceLevelLabels.containsKey(widget.child.financeLevel)
        ? widget.child.financeLevel
        : 'child';
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickBirthDate() async {
    final parsed = DateTime.tryParse(_birthDate) ?? DateTime(2014, 9, 5);
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: parsed.isAfter(now) ? now : parsed,
      firstDate: DateTime(1920, 1, 1),
      lastDate: now,
      locale: const Locale('tr', 'TR'),
    );
    if (picked != null && mounted) {
      setState(() {
        _birthDate = formatIsoDateOnly(picked);
        _error = null;
      });
    }
  }

  Future<void> _save() async {
    final trimmedName = _nameCtrl.text.trim();
    if (trimmedName.length < 2) {
      setState(() => _error = 'Ad en az iki karakter olmalı.');
      return;
    }
    if (_birthDate.isEmpty) {
      setState(() => _error = 'Doğum tarihi boş olamaz.');
      return;
    }

    setState(() {
      _isSaving = true;
      _error = null;
    });

    try {
      await ref
          .read(familyProvider.notifier)
          .updateChild(
            childId: widget.child.id,
            name: trimmedName,
            birthDate: _birthDate,
            financeLevel: _financeLevel,
          );
      if (!mounted) return;
      showAppToast(context, 'Profil güncellendi.');
      Navigator.of(context).pop();
    } on ApiError catch (err) {
      if (mounted) setState(() => _error = err.detail);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Çocuk profili güncellenemedi.');
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _confirmRemove() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Profili aileden kaldır'),
        content: Text(
          '${widget.child.name} profilini aileden kaldırmak istiyor musun? Bu profile bağlı kayıtlar da silinir.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: context.colors.destructive,
              foregroundColor: context.colors.destructiveForeground,
            ),
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            child: const Text('Aileden kaldır'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() {
      _isRemoving = true;
      _error = null;
    });
    try {
      await ref.read(familyProvider.notifier).deleteChild(widget.child.id);
      if (!mounted) return;
      showAppToast(context, 'Profil aileden kaldırıldı.');
      Navigator.of(context).pop();
    } on ApiError catch (err) {
      if (mounted) setState(() => _error = err.detail);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Profil kaldırılamadı, tekrar dener misin?');
      }
    } finally {
      if (mounted) setState(() => _isRemoving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final busy = _isSaving || _isRemoving;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              'Profili düzenle',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 4),
            Text(
              '${widget.child.name} için doğum tarihi, koç dili ve aile kaydı ayarları.',
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: c.mutedForeground),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: c.muted.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: c.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    widget.child.name,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Aile çocuğu / ${formatMemberAgeText(widget.child.age, widget.child.ageStatus)} / ${familyFinanceLevelLabels[widget.child.financeLevel] ?? widget.child.financeLevel}',
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: c.mutedForeground),
                  ),
                ],
              ),
            ),
            if (_error != null) ...<Widget>[
              const SizedBox(height: 12),
              ErrorCallout(message: _error!),
            ],
            const SizedBox(height: 16),
            Text('Ad', style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 6),
            TextField(
              controller: _nameCtrl,
              enabled: !busy,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(hintText: 'Çocuğun adı'),
            ),
            const SizedBox(height: 14),
            Text('Doğum tarihi', style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 6),
            InkWell(
              onTap: busy ? null : _pickBirthDate,
              borderRadius: BorderRadius.circular(18),
              child: InputDecorator(
                decoration: const InputDecoration(
                  suffixIcon: Icon(LucideIcons.calendar, size: 18),
                ),
                child: Text(
                  _birthDate.isEmpty
                      ? 'Tarih seç'
                      : formatDateKeyTR(_birthDate),
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text('Koç dili', style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 6),
            DropdownButtonFormField<String>(
              initialValue: _financeLevel,
              items: familyFinanceLevelLabels.entries
                  .map(
                    (e) => DropdownMenuItem<String>(
                      value: e.key,
                      child: Text(e.value),
                    ),
                  )
                  .toList(),
              onChanged: busy
                  ? null
                  : (value) {
                      if (value != null) {
                        setState(() => _financeLevel = value);
                      }
                    },
            ),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: c.destructive.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: c.destructive.withValues(alpha: 0.3)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Aile kaydı',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Profili aileden kaldırırsan bu profile bağlı kayıtlar da silinir. Demo dışında bu işlemi dikkatli kullan.',
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: c.mutedForeground, height: 1.5),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: c.destructive,
                      foregroundColor: c.destructiveForeground,
                    ),
                    onPressed: busy ? null : _confirmRemove,
                    icon: _isRemoving
                        ? SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: c.destructiveForeground,
                            ),
                          )
                        : const Icon(LucideIcons.trash2, size: 16),
                    label: Text(
                      _isRemoving ? 'Kaldırılıyor...' : 'Aileden kaldır',
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: <Widget>[
                Expanded(
                  child: OutlinedButton(
                    onPressed: busy ? null : () => Navigator.of(context).pop(),
                    child: const Text('Vazgeç'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: FilledButton.icon(
                    onPressed: busy ? null : _save,
                    icon: _isSaving
                        ? SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: c.primaryForeground,
                            ),
                          )
                        : const Icon(LucideIcons.pencil, size: 16),
                    label: Text(
                      _isSaving ? 'Kaydediliyor...' : 'Değişiklikleri kaydet',
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
