import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:cuzdan_kocu/core/api/api_exception.dart';
import 'package:cuzdan_kocu/core/format/date_format.dart';
import 'package:cuzdan_kocu/core/format/text_case.dart';
import 'package:cuzdan_kocu/core/models/family_models.dart';
import 'package:cuzdan_kocu/core/widgets/feedback.dart';
import 'package:cuzdan_kocu/core/widgets/ledger_sheet.dart';
import 'package:cuzdan_kocu/core/widgets/section_header.dart';
import 'package:cuzdan_kocu/features/family/application/family_calculations.dart';
import 'package:cuzdan_kocu/features/family/application/family_controller.dart';
import 'package:cuzdan_kocu/features/family/presentation/family_widgets.dart';

/// Default birth date and finance level, as on the web form.
const String _defaultBirthDate = '2014-09-05';
const String _defaultFinanceLevel = 'child';

/// "Yeni profil ekle": creates a child profile (`POST /api/family/children`).
class FamilyAddChildForm extends ConsumerStatefulWidget {
  const FamilyAddChildForm({super.key});

  @override
  ConsumerState<FamilyAddChildForm> createState() => _FamilyAddChildFormState();
}

class _FamilyAddChildFormState extends ConsumerState<FamilyAddChildForm> {
  final TextEditingController _nameController = TextEditingController();
  String _birthDate = _defaultBirthDate;
  String _financeLevel = _defaultFinanceLevel;
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _onBirthDateChanged(String value) {
    setState(() {
      _birthDate = value;
      _financeLevel = suggestedFinanceLevel(value, istanbulNow());
    });
  }

  Future<void> _submit() async {
    final name = _nameController.text.trim();
    if (name.isEmpty || _birthDate.isEmpty) {
      setState(() => _error = 'Aile üyesinin adı ve doğum tarihi gerekli.');
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await ref
          .read(familyControllerProvider.notifier)
          .createChild(
            ChildCreateInput(name: name, birthDate: _birthDate, financeLevel: _financeLevel),
          );
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = error.message;
      });
      return;
    }
    if (!mounted) return;
    setState(() {
      _submitting = false;
      _nameController.clear();
      _birthDate = _defaultBirthDate;
      _financeLevel = _defaultFinanceLevel;
    });
    showAppMessage(context, 'Aile üyesi profili eklendi.');
  }

  @override
  Widget build(BuildContext context) {
    final error = _error;
    return LedgerSheet(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SectionHeader(eyebrow: upperTr('Çocuk profili'), title: 'Yeni profil ekle'),
          const SizedBox(height: 16),
          TextField(
            controller: _nameController,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'Ad', hintText: 'Çocuğun adı'),
          ),
          const SizedBox(height: 12),
          FamilyBirthDateField(value: _birthDate, onChanged: _onBirthDateChanged),
          const SizedBox(height: 12),
          FamilyFinanceLevelField(
            value: _financeLevel,
            onChanged: (value) => setState(() => _financeLevel = value),
          ),
          if (error != null) ...<Widget>[
            const SizedBox(height: 14),
            FamilyErrorNote(message: error),
          ],
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _submitting ? null : _submit,
            icon: const Icon(Icons.person_add_alt_1, size: 18),
            label: Text(_submitting ? 'Ekleniyor...' : 'Aile üyesi ekle'),
          ),
        ],
      ),
    );
  }
}
