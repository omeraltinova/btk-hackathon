import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/format.dart';
import '../../../core/money_input.dart';
import '../../../data/category_groups.dart';
import '../../../data/api_client.dart';
import '../../../data/session.dart';
import '../../../shared/widgets.dart';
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
    this.description =
        'Tutar, tarih, kategori ve not alanlarını güncelleyebilirsin.',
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
  DateTime? _originalWall;
  DateTime? _originalInstant;
  String? _amountError;
  String? _merchantError;
  String? _formError;
  String? _ownerId;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final session = ref.read(sessionProvider);
    _ownerId = session.isLoggedIn ? session.effectiveUser.id : null;
    _type = widget.transaction.type;
    _amount = TextEditingController(
      text: amountInput(widget.transaction.amount),
    );
    _merchant = TextEditingController(text: widget.transaction.merchant ?? '');
    _note = TextEditingController(text: widget.transaction.description ?? '');
    _categoryId = widget.transaction.categoryId;
    _originalWall = istanbulWallTime(widget.transaction.occurredAt);
    _originalInstant = DateTime.tryParse(
      widget.transaction.occurredAt,
    )?.toUtc();
    _occurredAt = _originalWall ?? istanbulNow();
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
      lastDate: istanbulNow().add(const Duration(days: 365)),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_occurredAt),
    );
    if (time == null || !mounted) return;
    setState(() {
      _occurredAt = DateTime.utc(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      );
    });
  }

  Future<void> _submit() async {
    if (_saving) return;
    final session = ref.read(sessionProvider);
    if (_ownerId == null ||
        !session.isLoggedIn ||
        session.effectiveUser.id != _ownerId) {
      setState(
        () => _formError = 'Profil değişti. İşlemi yeniden açıp düzenle.',
      );
      return;
    }
    final amountRaw = _amount.text.trim();
    final merchant = _merchant.text.trim();
    setState(() {
      _amountError =
          isValidAmount(amountRaw) &&
              amountToKurus(normalizeAmountInput(amountRaw)) > 0
          ? null
          : 'Tutarı 1250,50 biçiminde girer misin?';
      _merchantError = merchant.isEmpty ? 'Satıcı veya kaynak zorunlu.' : null;
      _formError = null;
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
        'occurred_at':
            (_occurredAt == _originalWall && _originalInstant != null
                    ? _originalInstant!
                    : istanbulWallToUtc(_occurredAt))
                .toIso8601String(),
      });
      if (!mounted) return;
      final current = ref.read(sessionProvider);
      if (current.isLoggedIn && current.effectiveUser.id == _ownerId) {
        Navigator.pop(context);
      }
    } catch (error) {
      if (mounted) {
        setState(
          () => _formError = error is ApiException
              ? error.detail
              : 'İşlem güncellenemedi, tekrar dener misin?',
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return PopScope(
      canPop: !_saving,
      child: Dialog(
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
                      final stillValid = categoriesForType(
                        widget.categories,
                        value,
                      ).any((c) => c.id == _categoryId);
                      setState(() {
                        _type = value;
                        if (!stillValid) _categoryId = null;
                      });
                    },
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _amount,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: 'Tutar',
                      errorText: _amountError,
                    ),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    key: ValueKey(_type),
                    initialValue: _categoryId,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Kategori'),
                    items: [
                      const DropdownMenuItem(
                        value: null,
                        child: Text('Kategori seçme'),
                      ),
                      if (_categoryId != null &&
                          !_typeCategories.any((c) => c.id == _categoryId))
                        DropdownMenuItem(
                          value: _categoryId,
                          child: const Text('Mevcut kategori (kullanılamıyor)'),
                        ),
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
                  if (_formError != null) ...[
                    const SizedBox(height: 10),
                    ErrorBanner(message: _formError!),
                  ],
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _saving ? null : _submit,
                      child: Text(
                        _saving ? 'Kaydediliyor...' : 'İşlemi güncelle',
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: _saving ? null : () => Navigator.pop(context),
                    child: const Text('Vazgeç'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
