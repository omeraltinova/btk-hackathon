import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/format.dart';
import '../../../core/money_input.dart';
import '../../../data/api_client.dart';
import '../../../data/category_groups.dart';
import '../../../data/models.dart';
import '../../../data/services.dart';
import '../../../data/session.dart';
import '../../../shared/widgets.dart';

/// OCR candidate review dialog (mobile port of ReceiptConfirmDialog.tsx).
///
/// Nothing is written to the ledger until the user confirms here.
class ReceiptConfirmDialog extends ConsumerStatefulWidget {
  final ReceiptCandidate candidate;
  final List<Category> categories;
  final void Function(Transaction transaction)? onConfirmed;
  final Uint8List? localPreview;

  const ReceiptConfirmDialog({
    super.key,
    required this.candidate,
    required this.categories,
    this.onConfirmed,
    this.localPreview,
  });

  @override
  ConsumerState<ReceiptConfirmDialog> createState() =>
      _ReceiptConfirmDialogState();
}

class _ReceiptConfirmDialogState extends ConsumerState<ReceiptConfirmDialog> {
  late final TextEditingController _amount;
  late final TextEditingController _merchant;
  late final TextEditingController _note;
  String? _categoryId;
  late DateTime _occurredAt;
  DateTime? _originalWall;
  DateTime? _originalInstant;
  String? _amountError;
  String? _merchantError;
  String? _formError;
  String? _ownerId;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _merchant = TextEditingController(text: widget.candidate.merchant ?? '');
    _amount = TextEditingController(text: amountInput(widget.candidate.amount));
    _note = TextEditingController(text: widget.candidate.description);
    final suggestedCategory = widget.candidate.categoryId;
    _categoryId =
        _expenseCategories.any((category) => category.id == suggestedCategory)
        ? suggestedCategory
        : null;
    final session = ref.read(sessionProvider);
    _ownerId = session.isLoggedIn ? session.effectiveUser.id : null;
    _originalWall = istanbulWallTime(widget.candidate.occurredAt);
    _originalInstant = DateTime.tryParse(widget.candidate.occurredAt)?.toUtc();
    _occurredAt = _originalWall ?? istanbulNow();
  }

  @override
  void dispose() {
    _amount.dispose();
    _merchant.dispose();
    _note.dispose();
    super.dispose();
  }

  List<Category> get _expenseCategories =>
      categoriesForType(widget.categories, 'expense');

  Future<void> _pickDateTime() async {
    final date = await showDatePicker(
      context: context,
      locale: const Locale('tr', 'TR'),
      initialDate: _occurredAt,
      firstDate: DateTime(2000),
      lastDate: istanbulNow().add(const Duration(days: 1)),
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
    if (_submitting) return;
    final session = ref.read(sessionProvider);
    if (_ownerId == null ||
        !session.isLoggedIn ||
        session.effectiveUser.id != _ownerId) {
      setState(
        () => _formError = 'Profil değişti. Fişi yeniden yükleyip onayla.',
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
      _merchantError = merchant.isEmpty ? 'Satıcı zorunlu.' : null;
      _formError = null;
    });
    if (_amountError != null || _merchantError != null) return;

    setState(() => _submitting = true);
    try {
      final transaction = await ref.read(transactionServiceProvider).create({
        'amount': normalizeAmountInput(amountRaw),
        'type': 'expense',
        'category_id': _categoryId,
        'merchant': merchant,
        'description': _note.text.trim().isEmpty ? null : _note.text.trim(),
        'occurred_at':
            (_occurredAt == _originalWall && _originalInstant != null
                    ? _originalInstant!
                    : istanbulWallToUtc(_occurredAt))
                .toIso8601String(),
        'source': 'receipt_ocr',
        'receipt_image_url': widget.candidate.receiptImageUrl,
        'raw_ocr_data': widget.candidate.rawOcrData,
      });
      if (!mounted) return;
      final current = ref.read(sessionProvider);
      if (!current.isLoggedIn || current.effectiveUser.id != _ownerId) return;
      widget.onConfirmed?.call(transaction);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(
          () => _formError = e is ApiException
              ? e.detail
              : 'Fiş işleme yazılamadı, tekrar dener misin?',
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final confidence =
        ((double.tryParse(widget.candidate.confidence.replaceAll(',', '.')) ??
                    0) *
                100)
            .round();

    return PopScope(
      canPop: !_submitting,
      child: Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 620),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Fişi onayla',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: scheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'İşleme yazılmadan önce tutarı, tarihi ve kategoriyi kontrol et.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: scheme.onSurface.withValues(alpha: 0.6),
                    ),
                  ),
                  const SizedBox(height: 14),
                  // Image preview.
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: SizedBox(
                      height: 150,
                      width: double.infinity,
                      child: widget.localPreview != null
                          ? Image.memory(
                              widget.localPreview!,
                              fit: BoxFit.cover,
                            )
                          : widget.candidate.receiptImageUrl.isEmpty
                          ? Icon(
                              Icons.receipt_outlined,
                              size: 40,
                              color: scheme.onSurface.withValues(alpha: 0.35),
                            )
                          : Image.network(
                              widget.candidate.receiptImageUrl,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => Icon(
                                Icons.receipt_outlined,
                                size: 40,
                                color: scheme.onSurface.withValues(alpha: 0.35),
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  // OCR tape.
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      color: scheme.surfaceContainerHighest.withValues(
                        alpha: 0.4,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            const Eyebrow('OCR güveni'),
                            Text(
                              '%$confidence',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                color: scheme.primary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        if (widget.candidate.items.isEmpty)
                          const Text('Satır kalemi bulunamadı.')
                        else
                          ...widget.candidate.items
                              .take(5)
                              .map(
                                (item) => Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 2,
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          item.name,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 12.5,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        formatAmount(item.amount),
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _merchant,
                    decoration: InputDecoration(
                      labelText: 'Satıcı',
                      hintText: 'Satıcı adı',
                      errorText: _merchantError,
                    ),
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
                  DropdownButtonFormField<String>(
                    initialValue: _categoryId,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Kategori'),
                    items: [
                      const DropdownMenuItem(
                        value: null,
                        child: Text('Kategori seçme'),
                      ),
                      ..._expenseCategories.map(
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
                  TextField(
                    controller: _note,
                    decoration: const InputDecoration(
                      labelText: 'Not',
                      hintText: 'Kısa açıklama',
                    ),
                    maxLines: 2,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Önerilen kayıt: ${widget.candidate.merchant ?? 'Fiş'} / ${formatDateTr(widget.candidate.occurredAt)}',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: scheme.onSurface.withValues(alpha: 0.55),
                    ),
                  ),
                  if (_formError != null) ...[
                    const SizedBox(height: 10),
                    ErrorBanner(message: _formError!),
                  ],
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _submitting ? null : _submit,
                      child: Text(
                        _submitting
                            ? 'İşleme yazılıyor...'
                            : 'Fişi işleme dönüştür',
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: _submitting
                        ? null
                        : () => Navigator.pop(context),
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
