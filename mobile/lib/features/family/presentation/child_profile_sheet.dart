import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:cuzdan_kocu/core/api/api_exception.dart';
import 'package:cuzdan_kocu/core/models/family_models.dart';
import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/core/widgets/feedback.dart';
import 'package:cuzdan_kocu/core/widgets/receipt_tape.dart';
import 'package:cuzdan_kocu/features/family/application/family_controller.dart';
import 'package:cuzdan_kocu/features/family/presentation/family_format.dart';
import 'package:cuzdan_kocu/features/family/presentation/family_widgets.dart';

/// How the profile sheet closed. The caller shows the confirmation message.
enum ChildProfileSheetResult { saved, removed }

/// Opens "Profili düzenle" for a child profile: the mobile form of the web dialog.
Future<ChildProfileSheetResult?> showChildProfileSheet(BuildContext context, FamilyMember member) {
  return showModalBottomSheet<ChildProfileSheetResult>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (sheetContext) => _ChildProfileSheet(member: member),
  );
}

class _ChildProfileSheet extends ConsumerStatefulWidget {
  const _ChildProfileSheet({required this.member});

  final FamilyMember member;

  @override
  ConsumerState<_ChildProfileSheet> createState() => _ChildProfileSheetState();
}

class _ChildProfileSheetState extends ConsumerState<_ChildProfileSheet> {
  late final TextEditingController _nameController;
  late String _birthDate;
  late String _financeLevel;
  bool _saving = false;
  bool _removing = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final user = widget.member.user;
    _nameController = TextEditingController(text: user.name);
    _birthDate = user.birthDate ?? '';
    _financeLevel = financeLevelLabels.containsKey(user.financeLevel)
        ? user.financeLevel
        : 'beginner';
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _nameController.text.trim();
    if (name.length < 2) {
      setState(() => _error = 'Ad en az iki karakter olmalı.');
      return;
    }
    if (_birthDate.isEmpty) {
      setState(() => _error = 'Doğum tarihi boş olamaz.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref
          .read(familyControllerProvider.notifier)
          .updateChild(
            widget.member.user.id,
            ChildUpdateInput(name: name, birthDate: _birthDate, financeLevel: _financeLevel),
          );
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = error.message;
      });
      return;
    }
    if (!mounted) return;
    Navigator.of(context).pop(ChildProfileSheetResult.saved);
  }

  Future<void> _remove() async {
    final name = widget.member.user.name;
    final confirmed = await showConfirmDialog(
      context,
      title: 'Aileden kaldır',
      message:
          '$name profilini aileden kaldırmak istiyor musun? Bu profile bağlı kayıtlar da silinir.',
      confirmLabel: 'Aileden kaldır',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    setState(() {
      _removing = true;
      _error = null;
    });
    try {
      await ref.read(familyControllerProvider.notifier).removeChild(widget.member.user.id);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _removing = false;
        _error = error.message;
      });
      return;
    }
    if (!mounted) return;
    Navigator.of(context).pop(ChildProfileSheetResult.removed);
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final user = widget.member.user;
    final busy = _saving || _removing;
    final error = _error;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text('Profili düzenle', style: textTheme.headlineSmall),
            const SizedBox(height: 6),
            Text(
              '${user.name} için doğum tarihi, koç dili ve aile kaydı ayarları.',
              style: textTheme.bodyMedium?.copyWith(color: palette.mutedForeground),
            ),
            const SizedBox(height: 16),
            ReceiptTape(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(user.name, style: textTheme.titleLarge),
                  const SizedBox(height: 4),
                  Text(
                    'Aile çocuğu / ${memberAgeText(user.age, user.ageStatus)} / '
                    '${financeLevelLabel(user.financeLevel)}',
                    style: textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _nameController,
              enabled: !busy,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Ad'),
            ),
            const SizedBox(height: 12),
            FamilyBirthDateField(
              value: _birthDate,
              onChanged: (value) => setState(() => _birthDate = value),
            ),
            const SizedBox(height: 12),
            FamilyFinanceLevelField(
              value: _financeLevel,
              onChanged: (value) => setState(() => _financeLevel = value),
            ),
            const SizedBox(height: 16),
            DecoratedBox(
              decoration: BoxDecoration(
                color: palette.destructive.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(palette.radiusLarge),
                border: Border.all(color: palette.destructive.withValues(alpha: 0.25)),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text('Aile kaydı', style: textTheme.titleLarge),
                    const SizedBox(height: 6),
                    Text(
                      'Profili aileden kaldırırsan bu profile bağlı kayıtlar da silinir. '
                      'Demo dışında bu işlemi dikkatli kullan.',
                      style: textTheme.bodyMedium?.copyWith(color: palette.mutedForeground),
                    ),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: busy ? null : _remove,
                      style: FilledButton.styleFrom(
                        backgroundColor: palette.destructive,
                        foregroundColor: palette.destructiveForeground,
                        minimumSize: const Size(0, 40),
                      ),
                      icon: const Icon(Icons.delete_outline, size: 18),
                      label: Text(_removing ? 'Kaldırılıyor...' : 'Aileden kaldır'),
                    ),
                  ],
                ),
              ),
            ),
            if (error != null) ...<Widget>[
              const SizedBox(height: 14),
              FamilyErrorNote(message: error),
            ],
            const SizedBox(height: 16),
            FilledButton(
              onPressed: busy ? null : _save,
              child: Text(_saving ? 'Kaydediliyor...' : 'Değişiklikleri kaydet'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Vazgeç'),
            ),
          ],
        ),
      ),
    );
  }
}
