import 'package:flutter/material.dart';

import '../../core/format/category_groups.dart';
import '../../core/format/datetime_tr.dart';
import '../../core/format/money.dart';
import '../../core/models/models.dart';
import '../../core/network/api_client.dart';
import '../../theme/ledger_surfaces.dart';
import '../../theme/ledger_tokens.dart';

/// Modal bottom sheet to edit an existing transaction (`PATCH /api/transactions/{id}`).
/// Mirrors `frontend/components/TransactionEditDialog.tsx`.
Future<AppTransaction?> showTransactionEditSheet(
  BuildContext context, {
  required ApiClient api,
  required AppTransaction transaction,
  required List<Category> categories,
}) {
  return showModalBottomSheet<AppTransaction>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: context.ledger.card,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) => _TransactionEditSheet(
      api: api,
      transaction: transaction,
      categories: categories,
    ),
  );
}

class _TransactionEditSheet extends StatefulWidget {
  const _TransactionEditSheet({
    required this.api,
    required this.transaction,
    required this.categories,
  });

  final ApiClient api;
  final AppTransaction transaction;
  final List<Category> categories;

  @override
  State<_TransactionEditSheet> createState() => _TransactionEditSheetState();
}

class _TransactionEditSheetState extends State<_TransactionEditSheet> {
  late String _type;
  late String _categoryId;
  late DateTime _occurredWallClock;
  late final TextEditingController _amountCtrl;
  late final TextEditingController _merchantCtrl;
  late final TextEditingController _descCtrl;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _type = widget.transaction.type == 'income' ? 'income' : 'expense';
    _amountCtrl = TextEditingController(text: amountInput(widget.transaction.amount));
    _merchantCtrl = TextEditingController(text: widget.transaction.merchant ?? '');
    _descCtrl = TextEditingController(text: widget.transaction.description ?? '');
    final parsed = tryParseDateTime(widget.transaction.occurredAt);
    _occurredWallClock = parsed != null ? toIstanbulWallClock(parsed) : istanbulNow();

    _categoryId = defaultCategoryForType(
      widget.categories,
      _type,
      currentId: widget.transaction.categoryId ?? '',
    );
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _merchantCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDateAndTime() async {
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: _occurredWallClock,
      firstDate: DateTime(2015),
      lastDate: istanbulNow().add(const Duration(days: 365)),
    );
    if (pickedDate == null || !mounted) return;
    final pickedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_occurredWallClock),
    );
    if (!mounted) return;
    setState(() {
      _occurredWallClock = DateTime(
        pickedDate.year,
        pickedDate.month,
        pickedDate.day,
        pickedTime?.hour ?? _occurredWallClock.hour,
        pickedTime?.minute ?? _occurredWallClock.minute,
      );
    });
  }

  Future<void> _save() async {
    final merchant = _merchantCtrl.text.trim();
    if (merchant.isEmpty) {
      setState(() => _error = 'Satıcı veya kısa başlık gerekli.');
      return;
    }
    final normalizedAmount = normalizeAmountInput(_amountCtrl.text);
    if (!isValidPositiveAmount(normalizedAmount)) {
      setState(() => _error = "Tutarı 1250,50 biçiminde ve 0'dan büyük girer misin?");
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      final utcIso = fromIstanbulWallClock(_occurredWallClock).toUtc().toIso8601String();
      final updated = await widget.api.patch<AppTransaction>(
        '/api/transactions/${widget.transaction.id}',
        (json) => AppTransaction.fromJson(Map<String, dynamic>.from(json as Map)),
        body: <String, dynamic>{
          'amount': normalizedAmount,
          'type': _type,
          if (_categoryId.isNotEmpty) 'category_id': _categoryId,
          'merchant': merchant,
          'description': _descCtrl.text.trim().isEmpty ? null : _descCtrl.text.trim(),
          'occurred_at': utcIso,
        },
      );
      if (mounted) Navigator.of(context).pop(updated);
    } catch (err) {
      if (mounted) {
        setState(() {
          _error = err is ApiError ? err.detail : 'Kayıt güncellenemedi, tekrar dener misin?';
          _saving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final filteredCategories = sortCategories(categoriesForType(widget.categories, _type));
    final selectedValid = filteredCategories.any((c) => c.id == _categoryId);
    final dropdownValue = selectedValid
        ? _categoryId
        : (filteredCategories.isNotEmpty ? filteredCategories.first.id : null);

    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        4,
        16,
        MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Eyebrow('Kayıt düzenle'),
            const SizedBox(height: 4),
            Text('İşlem bilgilerini güncelle', style: context.displayStyle(size: 20)),
            const SizedBox(height: 12),
            if (_error != null) ...[
              ErrorBanner(message: _error!, onDismiss: () => setState(() => _error = null)),
              const SizedBox(height: 12),
            ],
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'expense', label: Text('Gider'), icon: Icon(Icons.south_west_rounded)),
                ButtonSegment(value: 'income', label: Text('Gelir'), icon: Icon(Icons.north_east_rounded)),
              ],
              selected: {_type},
              onSelectionChanged: (selection) {
                final nextType = selection.first;
                setState(() {
                  _type = nextType;
                  _categoryId = defaultCategoryForType(
                    widget.categories,
                    nextType,
                    currentId: _categoryId,
                  );
                });
              },
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _amountCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Tutar (₺) *',
                      hintText: '250,00',
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: InkWell(
                    onTap: _pickDateAndTime,
                    borderRadius: BorderRadius.circular(16),
                    child: InputDecorator(
                      decoration: const InputDecoration(labelText: 'Tarih ve saat'),
                      child: Text(
                        formatDateTimeTR(fromIstanbulWallClock(_occurredWallClock).toUtc().toIso8601String()),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (filteredCategories.isNotEmpty)
              DropdownButtonFormField<String>(
                key: ValueKey('cat-$_type-$dropdownValue'),
                initialValue: dropdownValue,
                decoration: const InputDecoration(labelText: 'Kategori'),
                items: filteredCategories
                    .map((cat) => DropdownMenuItem<String>(value: cat.id, child: Text(cat.name)))
                    .toList(),
                onChanged: (value) {
                  if (value != null) setState(() => _categoryId = value);
                },
              ),
            const SizedBox(height: 10),
            TextField(
              controller: _merchantCtrl,
              decoration: InputDecoration(
                labelText: _type == 'income' ? 'Kaynak / Kurum *' : 'İş yeri / Market *',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _descCtrl,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'Açıklama (isteğe bağlı)'),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _saving ? null : () => Navigator.of(context).pop(),
                    child: const Text('Vazgeç'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _saving ? null : _save,
                    icon: _saving
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.save_rounded, size: 18),
                    label: Text(_saving ? 'Kaydediliyor...' : 'Değişiklikleri kaydet'),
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
