import 'dart:typed_data';

import 'package:cuzdan_kocu/core/network/api_error.dart';
import 'package:cuzdan_kocu/core/theme/app_colors.dart';
import 'package:cuzdan_kocu/core/utils/format.dart';
import 'package:cuzdan_kocu/core/utils/money_input.dart';
import 'package:cuzdan_kocu/core/widgets/ledger_surfaces.dart';
import 'package:cuzdan_kocu/models/finance_models.dart';
import 'package:cuzdan_kocu/models/receipt_models.dart';
import 'package:cuzdan_kocu/state/dashboard_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Edit-before-save OCR confirmation sheet matching `ReceiptConfirmDialog.tsx`.
class ReceiptConfirmSheet extends ConsumerStatefulWidget {
  const ReceiptConfirmSheet({
    super.key,
    required this.candidate,
    required this.categories,
    this.previewBytes,
  });

  final ReceiptCandidateModel candidate;
  final List<CategoryModel> categories;
  final Uint8List? previewBytes;

  @override
  ConsumerState<ReceiptConfirmSheet> createState() =>
      _ReceiptConfirmSheetState();
}

class _ReceiptConfirmSheetState extends ConsumerState<ReceiptConfirmSheet> {
  late TextEditingController _merchantCtrl;
  late TextEditingController _amountCtrl;
  late TextEditingController _descCtrl;
  String? _categoryId;
  late DateTime _occurredAt;
  bool _isSubmitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final cand = widget.candidate;
    _merchantCtrl = TextEditingController(text: cand.merchant ?? '');
    _amountCtrl = TextEditingController(text: amountInput(cand.amount));
    _descCtrl = TextEditingController(text: cand.description);
    _categoryId = cand.categoryId;
    _occurredAt =
        tryParseIsoDateTime(cand.occurredAt)?.toLocal() ?? DateTime.now();
  }

  @override
  void dispose() {
    _merchantCtrl.dispose();
    _amountCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDateTime() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _occurredAt,
      firstDate: DateTime(2018),
      lastDate: DateTime(2035),
      locale: const Locale('tr', 'TR'),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_occurredAt),
    );
    setState(() {
      _occurredAt = DateTime(
        date.year,
        date.month,
        date.day,
        time?.hour ?? _occurredAt.hour,
        time?.minute ?? _occurredAt.minute,
      );
    });
  }

  Future<void> _submit() async {
    final normalized = normalizeAmountInput(_amountCtrl.text);
    if (!isValidAmount(normalized) || amountToKurus(normalized) <= 0) {
      setState(() => _error = 'Tutarı 1250,50 biçiminde girer misin?');
      return;
    }
    if (_merchantCtrl.text.trim().isEmpty) {
      setState(() => _error = 'Satıcı zorunlu.');
      return;
    }

    setState(() {
      _isSubmitting = true;
      _error = null;
    });

    try {
      final created = await ref
          .read(dashboardProvider.notifier)
          .createTransaction(
            amount: normalized,
            type: 'expense',
            categoryId: _categoryId,
            merchant: _merchantCtrl.text.trim(),
            description: _descCtrl.text.trim(),
            occurredAt: _occurredAt,
            source: 'receipt_ocr',
            receiptImageUrl: widget.candidate.receiptImageUrl,
            rawOcrData: widget.candidate.rawOcrData,
          );
      if (mounted) {
        Navigator.of(context).pop<TransactionModel>(created);
      }
    } on ApiError catch (err) {
      setState(() {
        _isSubmitting = false;
        _error = err.detail;
      });
    } catch (_) {
      setState(() {
        _isSubmitting = false;
        _error = 'Fiş işleme yazılamadı, tekrar dener misin?';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final cand = widget.candidate;
    final validCat = widget.categories.any((cat) => cat.id == _categoryId)
        ? _categoryId
        : null;

    return PopScope(
      canPop: !_isSubmitting,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.92,
          ),
          decoration: BoxDecoration(
            color: c.card,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border(top: BorderSide(color: c.border)),
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: c.border,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        'Fişi onayla',
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                    ),
                    IconButton(
                      onPressed: _isSubmitting
                          ? null
                          : () => Navigator.of(context).pop(),
                      icon: const Icon(LucideIcons.x, size: 20),
                    ),
                  ],
                ),
                Text(
                  'İşleme yazılmadan önce tutarı, tarihi ve kategoriyi kontrol et.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 14),
                if (widget.previewBytes != null) ...<Widget>[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: Container(
                      height: 180,
                      color: c.muted,
                      child: Image.memory(
                        widget.previewBytes!,
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                ReceiptTapeCard(
                  serrated: false,
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Text(
                            'OCR GÜVENİ',
                            style: Theme.of(context).textTheme.labelSmall,
                          ),
                          const Spacer(),
                          Text(
                            '%${cand.confidencePercent}',
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(
                                  color: c.primary,
                                  fontWeight: FontWeight.w900,
                                ),
                          ),
                        ],
                      ),
                      const Divider(height: 16),
                      if (cand.items.isEmpty)
                        Text(
                          'Satır kalemi bulunamadı.',
                          style: Theme.of(context).textTheme.bodySmall,
                        )
                      else
                        for (final item in cand.items.take(5))
                          Padding(
                            padding: const EdgeInsets.only(bottom: 5),
                            child: Row(
                              children: <Widget>[
                                Expanded(
                                  child: Text(
                                    item.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall,
                                  ),
                                ),
                                if (item.amount != null)
                                  MoneyText(
                                    formatKurus(amountToKurus(item.amount)),
                                    style: Theme.of(context).textTheme.bodySmall
                                        ?.copyWith(fontWeight: FontWeight.w700),
                                  ),
                              ],
                            ),
                          ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                if (_error != null) ...<Widget>[
                  ErrorCallout(message: _error!),
                  const SizedBox(height: 12),
                ],
                Row(
                  children: <Widget>[
                    Expanded(
                      child: TextField(
                        controller: _merchantCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Satıcı',
                          hintText: 'Satıcı adı',
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _amountCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(labelText: 'Tutar'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: _pickDateTime,
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'Tarih ve saat',
                      suffixIcon: Icon(LucideIcons.calendar, size: 18),
                    ),
                    child: Text(formatLocalDateTimeTR(_occurredAt)),
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String?>(
                  initialValue: validCat,
                  decoration: const InputDecoration(labelText: 'Kategori'),
                  items: <DropdownMenuItem<String?>>[
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('Kategori seçme'),
                    ),
                    ...widget.categories.map(
                      (cat) => DropdownMenuItem<String?>(
                        value: cat.id,
                        child: Text(
                          cat.isCustom ? '${cat.name} · özel' : cat.name,
                        ),
                      ),
                    ),
                  ],
                  onChanged: (v) => setState(() => _categoryId = v),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _descCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Not',
                    hintText: 'Kısa açıklama',
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: <Widget>[
                    Icon(LucideIcons.circleCheck, size: 15, color: c.primary),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Önerilen kayıt: ${cand.merchant ?? 'Fiş'} / ${formatDateTR(cand.occurredAt)}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: _isSubmitting ? null : _submit,
                  icon: _isSubmitting
                      ? SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: c.primaryForeground,
                          ),
                        )
                      : const Icon(LucideIcons.circleCheck, size: 18),
                  label: Text(
                    _isSubmitting
                        ? 'İşleme yazılıyor...'
                        : 'Fişi işleme dönüştür',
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
