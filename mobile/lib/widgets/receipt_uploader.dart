import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../core/api/api_exception.dart';
import '../core/format/tl_format.dart';
import '../core/theme/app_palette.dart';
import '../models/category.dart';
import '../models/transaction.dart';
import '../state/app_state.dart';
import 'forms.dart';
import 'ledger.dart';

/// Receipt capture → OCR candidate → user-confirmed transaction.
///
/// Mirrors the web flow: upload alone never writes a transaction; the user
/// reviews and confirms the candidate first (İK-11 / P6).
class ReceiptUploader extends StatefulWidget {
  const ReceiptUploader({
    super.key,
    required this.categories,
    required this.onConfirmed,
    this.onAskCoach,
    this.showHistory = true,
    this.receiptHistory = const [],
  });

  final List<Category> categories;
  final Future<void> Function(Transaction transaction) onConfirmed;
  final void Function(Transaction transaction)? onAskCoach;
  final bool showHistory;
  final List<Transaction> receiptHistory;

  @override
  State<ReceiptUploader> createState() => _ReceiptUploaderState();
}

class _ReceiptUploaderState extends State<ReceiptUploader> {
  final _picker = ImagePicker();
  Uint8List? _bytes;
  String? _filename;
  String? _contentType;
  ReceiptCandidate? _candidate;
  bool _uploading = false;
  String? _error;
  Transaction? _confirmed;

  Future<void> _pick(ImageSource source) async {
    setState(() => _error = null);
    try {
      final file = await _picker.pickImage(
        source: source,
        maxWidth: 2200,
        imageQuality: 88,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      final name = file.name.toLowerCase();
      final type = name.endsWith('.png')
          ? 'image/png'
          : name.endsWith('.webp')
          ? 'image/webp'
          : 'image/jpeg';
      if (!name.endsWith('.jpg') &&
          !name.endsWith('.jpeg') &&
          !name.endsWith('.png') &&
          !name.endsWith('.webp')) {
        setState(
          () => _error = 'Yalnızca JPG, PNG veya WEBP fişi yükleyebilirsin.',
        );
        return;
      }
      if (bytes.length > 5 * 1024 * 1024) {
        setState(() => _error = 'Fiş dosyası en fazla 5 MB olmalı.');
        return;
      }
      setState(() {
        _bytes = bytes;
        _filename = file.name;
        _contentType = type;
        _candidate = null;
        _confirmed = null;
      });
      await _upload();
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Fiş seçilemedi, tekrar dener misin?');
    }
  }

  Future<void> _upload() async {
    final bytes = _bytes;
    final filename = _filename;
    final contentType = _contentType;
    if (bytes == null || filename == null || contentType == null) return;
    setState(() {
      _uploading = true;
      _error = null;
    });
    try {
      final candidate = await context.read<AppState>().api.uploadReceipt(
        bytes: bytes,
        filename: filename,
        contentType: contentType,
      );
      if (!mounted) return;
      setState(() {
        _candidate = candidate;
        _uploading = false;
      });
      await _openConfirmSheet(candidate);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _uploading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Fiş okunamadı, daha net bir fotoğrafla tekrar dener misin?';
        _uploading = false;
      });
    }
  }

  Future<void> _openConfirmSheet(ReceiptCandidate candidate) async {
    final created = await showModalBottomSheet<Transaction>(
      context: context,
      isScrollControlled: true,
      builder: (context) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: _ReceiptConfirmSheet(
          candidate: candidate,
          imageBytes: _bytes,
          categories: widget.categories,
        ),
      ),
    );
    if (created == null || !mounted) return;
    setState(() {
      _confirmed = created;
      _candidate = null;
      _bytes = null;
      _filename = null;
      _contentType = null;
    });
    await widget.onConfirmed(created);
    if (!mounted) return;
    showAppSnack(context, 'Fiş işleme dönüştü.');
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: palette.card,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: palette.border, style: BorderStyle.solid),
          ),
          child: Column(
            children: [
              Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  color: palette.secondary,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.document_scanner_outlined,
                  color: palette.secondaryForeground,
                  size: 27,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Fişi masaya bırak',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 3),
              Text(
                'JPG, PNG veya WEBP. Maksimum 5 MB. OCR sonrası kaydı sen onaylarsın.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _uploading
                          ? null
                          : () => _pick(ImageSource.camera),
                      icon: const Icon(Icons.photo_camera_outlined, size: 18),
                      label: const Text('Kamera'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _uploading
                          ? null
                          : () => _pick(ImageSource.gallery),
                      icon: const Icon(Icons.photo_library_outlined, size: 18),
                      label: const Text('Galeri'),
                    ),
                  ),
                ],
              ),
              if (_uploading) ...[
                const SizedBox(height: 12),
                const LoadingBlock(label: 'Fiş okunuyor...'),
              ],
              if (_error != null) ...[
                const SizedBox(height: 10),
                ErrorNote(_error!),
              ],
            ],
          ),
        ),
        if (_bytes != null) ...[
          const SizedBox(height: 12),
          LedgerSheet(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.memory(
                    _bytes!,
                    width: 64,
                    height: 64,
                    fit: BoxFit.cover,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _filename ?? 'Fiş görseli',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      Text(
                        _candidate == null
                            ? 'OCR tamamlandı, onay bekliyor.'
                            : '${_candidate!.merchant ?? 'Fiş'} · ${TlFormat.money(_candidate!.amount)}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                if (_candidate != null)
                  TextButton(
                    onPressed: () => _openConfirmSheet(_candidate!),
                    child: const Text('Onayla'),
                  ),
              ],
            ),
          ),
        ],
        if (_confirmed != null) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: palette.savingsSoft,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: palette.savings.withValues(alpha: 0.4)),
            ),
            child: Row(
              children: [
                Icon(Icons.check_circle, color: palette.savings, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Fiş işleme dönüştü.',
                        style: Theme.of(context).textTheme.titleSmall
                            ?.copyWith(color: palette.savings),
                      ),
                      Text(
                        '${_confirmed!.displayMerchant} · ${TlFormat.money(_confirmed!.amount)}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                if (widget.onAskCoach != null)
                  TextButton(
                    onPressed: () => widget.onAskCoach!(_confirmed!),
                    child: const Text('Koça sor'),
                  ),
                IconButton(
                  tooltip: 'Kapat',
                  onPressed: () => setState(() => _confirmed = null),
                  icon: const Icon(Icons.close, size: 18),
                ),
              ],
            ),
          ),
        ],
        if (widget.showHistory && widget.receiptHistory.isNotEmpty) ...[
          const SizedBox(height: 16),
          SectionHeader(
            eyebrow: 'Fiş geçmişi',
            title: 'Onaylanan fişler',
            trailing: StatusPill(
              label: '${widget.receiptHistory.length}',
              color: palette.primary,
            ),
          ),
          const SizedBox(height: 6),
          ...widget.receiptHistory
              .take(8)
              .map(
                (transaction) => Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: palette.card,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: palette.border),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.receipt_long_outlined,
                          size: 17,
                          color: palette.mutedForeground,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                transaction.displayMerchant,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.titleSmall,
                              ),
                              Text(
                                TlFormat.dateTime(transaction.occurredAt),
                                style: Theme.of(context).textTheme.labelSmall,
                              ),
                            ],
                          ),
                        ),
                        Text(
                          TlFormat.transactionAmount(
                            transaction.amount,
                            transaction.type,
                          ),
                          style: Theme.of(context).textTheme.labelLarge
                              ?.copyWith(fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
        ],
      ],
    );
  }
}

class _ReceiptConfirmSheet extends StatefulWidget {
  const _ReceiptConfirmSheet({
    required this.candidate,
    required this.categories,
    this.imageBytes,
  });

  final ReceiptCandidate candidate;
  final List<Category> categories;
  final Uint8List? imageBytes;

  @override
  State<_ReceiptConfirmSheet> createState() => _ReceiptConfirmSheetState();
}

class _ReceiptConfirmSheetState extends State<_ReceiptConfirmSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _merchant;
  late final TextEditingController _amount;
  late final TextEditingController _description;
  late DateTime _occurredAt;
  String? _categoryId;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _merchant = TextEditingController(text: widget.candidate.merchant ?? '');
    _amount = TextEditingController(
      text: TlFormat.inputFromApi(widget.candidate.amount),
    );
    _description = TextEditingController(text: widget.candidate.description);
    _categoryId = widget.candidate.categoryId;
    _occurredAt =
        TlFormat.parseDateTime(widget.candidate.occurredAt) ??
        TlFormat.nowIstanbul();
  }

  @override
  void dispose() {
    _merchant.dispose();
    _amount.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final kurus = TlFormat.tryParseKurus(_amount.text);
    if (kurus == null || kurus <= 0) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final transaction = await context.read<AppState>().api.createTransaction(
        TransactionCreateInput(
          amount: TlFormat.toApiAmount(kurus),
          type: 'expense',
          categoryId: _categoryId,
          merchant: _merchant.text.trim(),
          description: _description.text.trim().isEmpty
              ? null
              : _description.text.trim(),
          occurredAt: TlFormat.toApiTimestamp(_occurredAt),
          source: 'receipt_ocr',
          receiptImageUrl: widget.candidate.receiptImageUrl,
          rawOcrData: widget.candidate.rawOcrData,
        ),
      );
      if (!mounted) return;
      Navigator.of(context).pop(transaction);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _saving = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Fiş işleme yazılamadı, tekrar dener misin?';
        _saving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final candidate = widget.candidate;
    final confidence = double.tryParse(candidate.confidence);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 4, 18, 22),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Fişi onayla',
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                        Text(
                          'Kayıt yalnızca sen onayladıktan sonra oluşur.',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  if (confidence != null)
                    StatusPill(
                      label: 'OCR %${(confidence * 100).toStringAsFixed(0)}',
                      color: confidence >= 0.7
                          ? palette.savings
                          : palette.warning,
                    ),
                ],
              ),
              const SizedBox(height: 12),
              if (widget.imageBytes != null)
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Image.memory(
                    widget.imageBytes!,
                    height: 150,
                    width: double.infinity,
                    fit: BoxFit.cover,
                  ),
                ),
              if (candidate.items.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  'Satır kalemleri',
                  style: Theme.of(context).textTheme.labelLarge,
                ),
                const SizedBox(height: 4),
                ...candidate.items
                    .take(6)
                    .map(
                      (item) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                item.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ),
                            Text(
                              item.amount == null
                                  ? ''
                                  : TlFormat.money(item.amount),
                              style: Theme.of(context).textTheme.labelSmall,
                            ),
                          ],
                        ),
                      ),
                    ),
              ],
              const SizedBox(height: 14),
              AppTextField(
                controller: _merchant,
                label: 'Satıcı',
                prefixIcon: Icons.storefront_outlined,
                validator: (value) => (value == null || value.trim().isEmpty)
                    ? 'Satıcı zorunlu.'
                    : null,
              ),
              const FieldGap(),
              AmountField(controller: _amount),
              const FieldGap(),
              DateTimeField(
                value: _occurredAt,
                onChanged: (value) => setState(() => _occurredAt = value),
              ),
              const FieldGap(),
              CategoryPicker(
                categories: widget.categories,
                value: _categoryId,
                onChanged: (value) => setState(() => _categoryId = value),
                label: 'Kategori',
              ),
              const FieldGap(),
              AppTextField(controller: _description, label: 'Not', maxLines: 2),
              if (_error != null) ...[
                const SizedBox(height: 10),
                ErrorNote(_error!),
              ],
              const SizedBox(height: 16),
              PrimaryButton(
                label: _saving ? 'Kaydediliyor...' : 'Fişi işleme dönüştür',
                loading: _saving,
                icon: Icons.check,
                onPressed: _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
