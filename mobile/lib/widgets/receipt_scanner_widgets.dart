// Receipt scanner & explicit confirmation bottom sheet mirroring
// `ReceiptUploader.tsx` and `ReceiptConfirmDialog.tsx`.
//
// Enforces İK-11 / US-4: uploading a receipt NEVER writes a transaction
// automatically — the user reviews OCR fields, line items, and confidence
// before explicitly confirming (`Onayla ve işlemlere ekle`).

import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../core/app_state.dart';
import '../core/formatters.dart';
import '../core/theme.dart';
import '../models/models.dart';
import 'ledger_primitives.dart';

const int _kMaxReceiptBytes = 5 * 1024 * 1024;

String inferImageMimeType(String filename) {
  final lower = filename.toLowerCase();
  if (lower.endsWith('.png')) return 'image/png';
  if (lower.endsWith('.webp')) return 'image/webp';
  return 'image/jpeg';
}

bool isSupportedImageFilename(String filename) {
  final lower = filename.toLowerCase();
  return lower.endsWith('.jpg') ||
      lower.endsWith('.jpeg') ||
      lower.endsWith('.png') ||
      lower.endsWith('.webp');
}

class ReceiptUploaderSection extends StatefulWidget {
  const ReceiptUploaderSection({
    super.key,
    required this.categories,
    required this.onTransactionCreated,
  });

  final List<Category> categories;
  final Future<void> Function(TransactionItem created) onTransactionCreated;

  @override
  State<ReceiptUploaderSection> createState() => _ReceiptUploaderSectionState();
}

class _ReceiptUploaderSectionState extends State<ReceiptUploaderSection> {
  final ImagePicker _picker = ImagePicker();
  bool _uploading = false;
  String? _error;
  TransactionItem? _lastConfirmed;

  Future<void> _pickAndUpload(ImageSource source) async {
    setState(() => _error = null);
    XFile? picked;
    try {
      picked = await _picker.pickImage(
        source: source,
        maxWidth: 2200,
        imageQuality: 88,
      );
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Kamera veya galeri açılamadı, izinleri kontrol eder misin?';
      });
      return;
    }
    if (picked == null || !mounted) return;

    final bytes = await picked.readAsBytes();
    if (!mounted) return;

    if (bytes.length > _kMaxReceiptBytes) {
      setState(() {
        _error = 'Fiş görseli en fazla 5 MB olabilir.';
      });
      return;
    }

    final filename = picked.name.isEmpty ? 'fis.jpg' : picked.name;
    final mime = picked.mimeType ?? inferImageMimeType(filename);
    if (mime != 'image/jpeg' &&
        mime != 'image/png' &&
        mime != 'image/webp' &&
        !isSupportedImageFilename(filename)) {
      setState(() {
        _error = 'Sadece JPG, PNG veya WEBP formatında fiş yükleyebilirsin.';
      });
      return;
    }

    final state = AppStateScope.of(context);
    setState(() => _uploading = true);
    try {
      final candidate = await state.api.uploadReceipt(
        bytes: bytes,
        filename: filename,
        contentType: mime,
      );
      if (!mounted) return;
      setState(() => _uploading = false);

      final created = await showModalBottomSheet<TransactionItem>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (BuildContext ctx) => ReceiptConfirmSheet(
          candidate: candidate,
          previewBytes: bytes,
          categories: widget.categories,
        ),
      );

      if (created != null && mounted) {
        setState(() => _lastConfirmed = created);
        await widget.onTransactionCreated(created);
      }
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _uploading = false;
        _error = err.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.ledger;
    final state = AppStateScope.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        ReceiptTapeCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const StampBadge(
                label: 'Fiş OCR',
                icon: Icons.document_scanner_rounded,
              ),
              const SizedBox(height: 10),
              Text(
                'Fişini çek veya galeriden seç',
                style: context.displayStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'JPG, PNG veya WEBP (en fazla 5 MB). OCR alanları önizlenir; sen onaylamadan işlem deftere yazılmaz.',
                style: TextStyle(
                  fontSize: 13.5,
                  color: tokens.mutedForeground,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 14),
              if (_uploading)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: tokens.primary.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: <Widget>[
                      const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2.3),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Fiş okunuyor ve kalemler ayrıştırılıyor...',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: tokens.foreground,
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              else
                Row(
                  children: <Widget>[
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () => _pickAndUpload(ImageSource.camera),
                        icon: const Icon(Icons.photo_camera_rounded, size: 18),
                        label: const Text('Kamerayla çek'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _pickAndUpload(ImageSource.gallery),
                        icon: const Icon(
                          Icons.photo_library_outlined,
                          size: 18,
                        ),
                        label: const Text('Galeriden seç'),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
        if (_error != null) ...<Widget>[
          const SizedBox(height: 10),
          ErrorBanner(message: _error!),
        ],
        if (_lastConfirmed != null) ...<Widget>[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: tokens.primary.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: tokens.primary.withValues(alpha: 0.4)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Icon(
                      Icons.check_circle_rounded,
                      color: tokens.primary,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Fiş kaydedildi: ${_lastConfirmed!.merchant ?? 'Market'} · ${formatAmountString(_lastConfirmed!.amount)}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerRight,
                  child: OutlinedButton.icon(
                    onPressed: () {
                      final tx = _lastConfirmed!;
                      state.sendPromptToChat(
                        message:
                            'Az önce kaydettiğim ${tx.merchant ?? 'fiş'} (${formatAmountString(tx.amount)}) harcamasının bu ayki bütçeme etkisini yorumlar mısın?',
                        source: 'dashboard',
                        title: 'Fiş analizi',
                        startNew: true,
                      );
                    },
                    icon: const Icon(
                      Icons.chat_bubble_outline_rounded,
                      size: 16,
                    ),
                    label: const Text('Koça sor'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class ReceiptConfirmSheet extends StatefulWidget {
  const ReceiptConfirmSheet({
    super.key,
    required this.candidate,
    required this.previewBytes,
    required this.categories,
  });

  final ReceiptCandidate candidate;
  final Uint8List previewBytes;
  final List<Category> categories;

  @override
  State<ReceiptConfirmSheet> createState() => _ReceiptConfirmSheetState();
}

class _ReceiptConfirmSheetState extends State<ReceiptConfirmSheet> {
  late final TextEditingController _merchantCtrl;
  late final TextEditingController _amountCtrl;
  late final TextEditingController _noteCtrl;
  late DateTime _occurredAtIstanbul;
  String _selectedCategoryId = '';
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _merchantCtrl = TextEditingController(
      text: widget.candidate.merchant ?? '',
    );
    _amountCtrl = TextEditingController(
      text: amountToEditableInput(widget.candidate.amount),
    );
    _noteCtrl = TextEditingController(text: widget.candidate.description);
    _occurredAtIstanbul =
        tryParseIstanbul(widget.candidate.occurredAt) ?? nowInIstanbul();

    final expenseCats = categoriesForType(
      widget.categories,
      TransactionType.expense,
    );
    if (widget.candidate.categoryId != null &&
        expenseCats.any((Category c) => c.id == widget.candidate.categoryId)) {
      _selectedCategoryId = widget.candidate.categoryId!;
    } else if (expenseCats.isNotEmpty) {
      _selectedCategoryId = expenseCats.first.id;
    }
  }

  @override
  void dispose() {
    _merchantCtrl.dispose();
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDateTime() async {
    final date = await showDatePicker(
      context: context,
      initialDate: DateTime(
        _occurredAtIstanbul.year,
        _occurredAtIstanbul.month,
        _occurredAtIstanbul.day,
      ),
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: _occurredAtIstanbul.hour,
        minute: _occurredAtIstanbul.minute,
      ),
    );
    if (!mounted) return;
    setState(() {
      _occurredAtIstanbul = DateTime.utc(
        date.year,
        date.month,
        date.day,
        time?.hour ?? _occurredAtIstanbul.hour,
        time?.minute ?? _occurredAtIstanbul.minute,
      );
    });
  }

  Future<void> _confirm() async {
    final merchant = _merchantCtrl.text.trim();
    if (merchant.isEmpty) {
      setState(() => _error = 'Mağaza veya kurum adını girer misin?');
      return;
    }
    final normalizedAmount = normalizeAmountInput(_amountCtrl.text);
    if (!isValidNormalizedAmount(normalizedAmount) ||
        amountToKurus(normalizedAmount) <= 0) {
      setState(() => _error = 'Geçerli bir tutar girer misin? (Örn. 245,90)');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });

    final state = AppStateScope.of(context);
    final occurredUtc = _occurredAtIstanbul.subtract(kIstanbulOffset);

    try {
      final created = await state.api.createTransaction(
        amount: normalizedAmount,
        type: TransactionType.expense,
        categoryId: _selectedCategoryId.isEmpty ? null : _selectedCategoryId,
        merchant: merchant,
        description: _noteCtrl.text.trim(),
        occurredAtIso: occurredUtc.toUtc().toIso8601String(),
        source: TransactionSource.receiptOcr,
        receiptImageUrl: widget.candidate.receiptImageUrl,
        rawOcrData: widget.candidate.rawOcrData,
      );
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(
        context,
      )?.showSnackBar(const SnackBar(content: Text('Fiş işlemlere eklendi.')));
      Navigator.of(context).pop(created);
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = err.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.ledger;
    final expenseCategories = categoriesForType(
      widget.categories,
      TransactionType.expense,
    );
    final confDouble =
        double.tryParse(widget.candidate.confidence.replaceAll(',', '.')) ?? 0;
    final confPct = confDouble <= 1.0
        ? (confDouble * 100).round()
        : confDouble.round();
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 18, 20, 24 + bottomInset),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Fişi kontrol et ve onayla',
                      style: context.displayStyle(fontSize: 22),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Kullanıcı onayı olmadan işlem yazılmaz.',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: tokens.primary,
                      ),
                    ),
                  ],
                ),
              ),
              StampBadge(
                label: 'OCR %$confPct',
                color: confPct >= 70 ? tokens.primary : tokens.accentForeground,
                tilted: false,
              ),
              IconButton(
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close_rounded),
                tooltip: 'İptal',
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: SizedBox(
              height: 150,
              width: double.infinity,
              child: Image.memory(widget.previewBytes, fit: BoxFit.cover),
            ),
          ),
          if (widget.candidate.items.isNotEmpty) ...<Widget>[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: tokens.muted.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: tokens.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'OKUNAN KALEMLER (${widget.candidate.items.length})',
                    style: context.eyebrowStyle(),
                  ),
                  const SizedBox(height: 6),
                  ...widget.candidate.items.map((ReceiptLineItem line) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              line.quantity != null && line.quantity!.isNotEmpty
                                  ? '${line.name} (${line.quantity})'
                                  : line.name,
                              style: const TextStyle(fontSize: 13),
                            ),
                          ),
                          if (line.amount != null)
                            Text(
                              formatAmountString(line.amount),
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          TextField(
            controller: _merchantCtrl,
            decoration: const InputDecoration(
              labelText: 'Mağaza / kurum (zorunlu)',
              hintText: 'Örn. BİM, Migros, İSKİ',
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Expanded(
                child: TextField(
                  controller: _amountCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Toplam tutar (₺)',
                    hintText: 'Örn. 345,50',
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: _pickDateTime,
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'Tarih ve saat',
                    ),
                    child: Text(
                      formatDateTimeObjectTR(_occurredAtIstanbul),
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            initialValue:
                expenseCategories.any(
                  (Category c) => c.id == _selectedCategoryId,
                )
                ? _selectedCategoryId
                : (expenseCategories.isNotEmpty
                      ? expenseCategories.first.id
                      : null),
            decoration: const InputDecoration(labelText: 'Kategori'),
            items: expenseCategories
                .map(
                  (Category c) => DropdownMenuItem<String>(
                    value: c.id,
                    child: Text(c.name),
                  ),
                )
                .toList(),
            onChanged: (String? v) {
              if (v != null) setState(() => _selectedCategoryId = v);
            },
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _noteCtrl,
            decoration: const InputDecoration(
              labelText: 'Açıklama / not',
              hintText: 'İsteğe bağlı not',
            ),
          ),
          if (_error != null) ...<Widget>[
            const SizedBox(height: 10),
            ErrorBanner(message: _error!),
          ],
          const SizedBox(height: 16),
          Row(
            children: <Widget>[
              Expanded(
                child: OutlinedButton(
                  onPressed: _saving ? null : () => Navigator.of(context).pop(),
                  child: const Text('Vazgeç'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: FilledButton.icon(
                  onPressed: _saving ? null : _confirm,
                  icon: _saving
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.check_rounded, size: 18),
                  label: const Text('Onayla ve işlemlere ekle'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
