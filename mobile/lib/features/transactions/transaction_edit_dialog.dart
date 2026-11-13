import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/money_input.dart';
import '../../../data/category_groups.dart';
import '../../../data/models.dart';

/// Edit-any-transaction dialog (mobile port of TransactionEditDialog.tsx).
///
/// Emits the update payload to [onSave]; the caller performs the PATCH and
/// list refresh so the dialog stays reusable across screens.
class TransactionEditDialog extends ConsumerStatefulWidget {
  final Transaction transaction;
  final List<Category> categories;
  final String title;
  final String description;
  final Future<void> Function(Map<String, dynamic> payload) onSave;

  const TransactionEditDialog({
    super.key,
    required this.transaction,
    required this.categories,
    required this.onSave,
    this.title = 'İşlemi düzenle',
    this.description = 'Tutar, tarih, kategori ve not alanlarını güncelleyebilirsin.',
  });

  @override
  ConsumerState<TransactionEditDialog> createState() =>
      _TransactionEditDialogState();
}

class _TransactionEditDialogState extends ConsumerState<TransactionEditDialog> {
  late final TextEditingController _amount;
  late final TextEditingController _merchant;
  late final TextEditingController _note;
  late String _type;
  String? _categoryId;
  late DateTime _occurredAt;
  String? _amountError;
  String? _merchantError;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _type = widget.transaction.type;
    _amount = TextEditingController(text: amountInput(widget.transaction.amount));
    _merchant =
        TextEditingController(text: widget.transaction.merchant ?? '');
    _note = TextEditingController(text: widget.transaction.description ?? '');
    _categoryId = widget.transaction.categoryId;
    _occurredAt = DateTime.tryParse(widget.transaction.occurredAt) ?? DateTime.now();
  }

  @override
  void dispose() {
    _amount.dispose();
    _merchant.dispose();
    _note.dispose();
    super.dispose();
  }

  List<Category> get _typeCategories =>
      categoriesForType(widget.categories, _type);

  Future<void> _pickDateTime() async {
    final date = await showDatePicker(
      context: context,
      locale: const Locale('tr', 'TR'),
      initialDate: _occurredAt,
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_occurredAt),
    );
    if (time == null || !mounted) return;
    setState(() {
      _occurredAt = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      );
    });
  }

  Future<void> _submit() async {
    final amountRaw = _amount.text.trim();
    final merchant = _merchant.text.trim();
    setState(() {
      _amountError = isValidAmount(amountRaw)
          ? null
          : 'Tutarı 1250,50 biçiminde girer misin?';
      _merchantError =
          merchant.isEmpty ? 'Satıcı veya kaynak zorunlu.' : null;
    });
    if (_amountError != null || _merchantError != null) return;

    setState(() => _saving = true);
    try {
      await widget.onSave({
        'amount': normalizeAmountInput(amountRaw),
        'type': _type,
        'category_id': _categoryId,
        'description': _note.text.trim().isEmpty ? null : _note.text.trim(),
        'merchant': merchant,
        'occurred_at': _occurredAt.toUtc().toIso8601String(),
      });
      if (mounted) Navigator.pop(context);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 600),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.title,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: scheme.onSurface,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  widget.description,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: scheme.onSurface.withValues(alpha: 0.6),
                  ),
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<String>(
                  initialValue: _type,
                  decoration: const InputDecoration(labelText: 'Tür'),
                  items: const [
                    DropdownMenuItem(value: 'expense', child: Text('Gider')),
                    DropdownMenuItem(value: 'income', child: Text('Gelir')),
                  ],
                  onChanged: (value) {
                    if (value == null) return;
                    // Clear the category when it is invalid for the new type.
                    final stillValid = _typeCategories.any(
                        (c) => c.id == _categoryId);
                    setState(() {
                      _type = value;
                      if (!stillValid) _categoryId = null;
                    });
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _amount,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: 'Tutar',
                    errorText: _amountError,
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: _categoryId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Kategori'),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('Kategori seçme')),
                    ..._typeCategories.map(
                      (c) => DropdownMenuItem(
                        value: c.id,
                        child: Text(
                          c.userId != null ? '${c.name} · özel' : c.name,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                  onChanged: (value) => setState(() => _categoryId = value),
                ),
                const SizedBox(height: 10),
                InkWell(
                  onTap: _pickDateTime,
                  borderRadius: BorderRadius.circular(12),
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'Tarih ve saat',
                    ),
                    child: Text(
                      DateFormat('dd.MM.yyyy HH:mm').format(_occurredAt),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _merchant,
                  decoration: InputDecoration(
                    labelText: 'Satıcı veya kaynak',
                    hintText: 'Örn. Migros, maaş, kira',
                    errorText: _merchantError,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _note,
                  decoration: const InputDecoration(
                    labelText: 'Not',
                    hintText: 'Kısa açıklama',
                  ),
                  maxLines: 2,
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _saving ? null : _submit,
                    child: Text(_saving ? 'Kaydediliyor...' : 'İşlemi güncelle'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
