import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../core/format/category_groups.dart';
import '../../core/format/datetime_tr.dart';
import '../../core/format/money.dart';
import '../../core/models/models.dart';
import '../../core/network/api_client.dart';
import '../../theme/ledger_surfaces.dart';
import '../../theme/ledger_tokens.dart';

/// Edit-before-save modal bottom sheet after Receipt OCR upload.
/// Mirrors `frontend/components/ReceiptConfirmDialog.tsx`.
Future<AppTransaction?> showReceiptConfirmSheet(
  BuildContext context, {
  required ApiClient api,
  required ReceiptCandidate candidate,
  required List<Category> categories,
  Uint8List? localImageBytes,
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
    builder: (ctx) => _ReceiptConfirmSheet(
      api: api,
      candidate: candidate,
      categories: categories,
      localImageBytes: localImageBytes,
    ),
  );
}

class _ReceiptConfirmSheet extends StatefulWidget {
  const _ReceiptConfirmSheet({
    required this.api,
    required this.candidate,
    required this.categories,
    this.localImageBytes,
  });

  final ApiClient api;
  final ReceiptCandidate candidate;
  final List<Category> categories;
  final Uint8List? localImageBytes;

  @override
  State<_ReceiptConfirmSheet> createState() => _ReceiptConfirmSheetState();
}

class _ReceiptConfirmSheetState extends State<_ReceiptConfirmSheet> {
  late final TextEditingController _merchantCtrl;
  late final TextEditingController _amountCtrl;
  late final TextEditingController _descCtrl;
  late DateTime _occurredWallClock;
  late String _categoryId;
  bool _saving = false;
  String? _error;

  late final List<Category> _expenseCategories;

  @override
  void initState() {
    super.initState();
    _expenseCategories = sortCategories(categoriesForType(widget.categories, 'expense'));
    _merchantCtrl = TextEditingController(text: widget.candidate.merchant ?? '');
    _amountCtrl = TextEditingController(text: amountInput(widget.candidate.amount));
    _descCtrl = TextEditingController(text: widget.candidate.description);
    final parsed = tryParseDateTime(widget.candidate.occurredAt);
    _occurredWallClock = parsed != null ? toIstanbulWallClock(parsed) : istanbulNow();

    final initialCat = defaultCategoryForType(
      widget.categories,
      'expense',
      currentId: widget.candidate.categoryId ?? '',
    );
    _categoryId = initialCat.isNotEmpty
        ? initialCat
        : (_expenseCategories.isNotEmpty ? _expenseCategories.first.id : '');
  }

  @override
  void dispose() {
    _merchantCtrl.dispose();
    _amountCtrl.dispose();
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

  Future<void> _submit() async {
    final merchant = _merchantCtrl.text.trim();
    if (merchant.isEmpty) {
      setState(() => _error = 'Satıcı veya iş yeri adı gerekli.');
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
      final saved = await widget.api.post<AppTransaction>(
        '/api/transactions',
        (json) => AppTransaction.fromJson(Map<String, dynamic>.from(json as Map)),
        body: <String, dynamic>{
          'amount': normalizedAmount,
          'type': 'expense',
          if (_categoryId.isNotEmpty) 'category_id': _categoryId,
          'merchant': merchant,
          'description': _descCtrl.text.trim().isEmpty ? null : _descCtrl.text.trim(),
          'occurred_at': utcIso,
          'source': 'receipt_ocr',
          'receipt_image_url': widget.candidate.receiptImageUrl.isNotEmpty
              ? widget.candidate.receiptImageUrl
              : null,
        },
      );
      if (mounted) Navigator.of(context).pop(saved);
    } catch (err) {
      if (mounted) {
        setState(() {
          _error = err is ApiError ? err.detail : 'Fiş kaydedilemedi, tekrar dener misin?';
          _saving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.ledger;
    final confNum = double.tryParse(widget.candidate.confidence.replaceAll(',', '.'));
    final confPercent = confNum == null
        ? null
        : confNum <= 1.0
            ? (confNum * 100).round()
            : confNum.round();
    final imageUrl = widget.candidate.receiptImageUrl.isNotEmpty
        ? widget.api.resolveMediaUrl(widget.candidate.receiptImageUrl)
        : null;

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
            Row(
              children: [
                const Expanded(child: Eyebrow('Fiş OCR onayı')),
                if (confPercent != null)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: palette.primary.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      'Güven: %$confPercent',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: palette.primary,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text('Kaydetmeden önce fişi kontrol et', style: context.displayStyle(size: 20)),
            const SizedBox(height: 12),
            if (widget.localImageBytes != null || imageUrl != null) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: Container(
                  width: double.infinity,
                  height: 160,
                  color: palette.muted.withValues(alpha: 0.35),
                  child: widget.localImageBytes != null
                      ? Image.memory(widget.localImageBytes!, fit: BoxFit.contain)
                      : Image.network(
                          imageUrl!,
                          fit: BoxFit.contain,
                          errorBuilder: (_, _, _) => Center(
                            child: Text(
                              'Fiş görseli yüklenemedi',
                              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                color: palette.mutedForeground,
                              ),
                            ),
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 12),
            ],
            if (widget.candidate.items.isNotEmpty) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: palette.background.withValues(alpha: 0.72),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: palette.border.withValues(alpha: 0.7)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'OKUNAN KALEMLER',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.0,
                        color: palette.mutedForeground,
                      ),
                    ),
                    const SizedBox(height: 6),
                    for (final item in widget.candidate.items.take(5))
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                item.quantity != null ? '${item.name} (${item.quantity})' : item.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ),
                            if (item.amount != null)
                              Text(
                                formatKurus(amountToKurus(item.amount)),
                                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  fontFeatures: const [FontFeature.tabularFigures()],
                                ),
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
            if (_error != null) ...[
              ErrorBanner(message: _error!, onDismiss: () => setState(() => _error = null)),
              const SizedBox(height: 12),
            ],
            TextField(
              controller: _merchantCtrl,
              decoration: const InputDecoration(labelText: 'İş yeri / Market *'),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _amountCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Tutar (₺) *',
                      hintText: '245,90',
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
            if (_expenseCategories.isNotEmpty)
              DropdownButtonFormField<String>(
                initialValue: _expenseCategories.any((c) => c.id == _categoryId)
                    ? _categoryId
                    : _expenseCategories.first.id,
                decoration: const InputDecoration(labelText: 'Kategori'),
                items: _expenseCategories
                    .map((cat) => DropdownMenuItem<String>(value: cat.id, child: Text(cat.name)))
                    .toList(),
                onChanged: (value) {
                  if (value != null) setState(() => _categoryId = value);
                },
              ),
            const SizedBox(height: 10),
            TextField(
              controller: _descCtrl,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'Not (isteğe bağlı)'),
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
                    onPressed: _saving ? null : _submit,
                    icon: _saving
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.check_rounded, size: 18),
                    label: Text(_saving ? 'Kaydediliyor...' : 'Deftere kaydet'),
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
