import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../core/api_client.dart';
import '../core/auth_store.dart';
import '../core/formatters.dart';
import '../core/models.dart';
import '../widgets/common.dart';

/// Receipt capture → OCR candidate → confirm dialog → transaction.
/// Web parity: `ReceiptUploader` + `ReceiptConfirmDialog`.
class ReceiptUploader extends StatefulWidget {
  const ReceiptUploader({
    super.key,
    required this.categories,
    required this.onSaved,
  });

  final List<Category> categories;
  final VoidCallback onSaved;

  @override
  State<ReceiptUploader> createState() => _ReceiptUploaderState();
}

class _ReceiptUploaderState extends State<ReceiptUploader> {
  final _picker = ImagePicker();
  bool _busy = false;
  String? _status;

  Future<void> _pick(ImageSource source) async {
    final api = context.read<AuthStore>().api;
    final file = await _picker.pickImage(
      source: source,
      maxWidth: 1600,
      imageQuality: 85,
    );
    if (file == null || !mounted) return;
    setState(() {
      _busy = true;
      _status = 'Fiş okunuyor…';
    });
    try {
      final candidate = await api.uploadReceipt(
        filePath: file.path,
        filename: file.name.isNotEmpty ? file.name : 'fis.jpg',
        contentType: 'image/jpeg',
      );
      if (!mounted) return;
      setState(() => _status = null);
      await _confirm(context, candidate);
    } on ApiError catch (e) {
      if (mounted) {
        setState(() => _status = null);
        showSnack(context, e.message, error: true);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirm(
      BuildContext context, ReceiptCandidate candidate) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _ReceiptConfirmDialog(
        candidate: candidate,
        categories: widget.categories,
      ),
    );
    if (saved == true) widget.onSaved();
  }

  @override
  Widget build(BuildContext context) {
    return LedgerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionTitle(
              eyebrow: 'Fiş tara', title: 'Fotoğrafı çek, gerisi bizde'),
          const SizedBox(height: 6),
          Text(
            'Fişin fotoğrafını çek; koç tutarı, marketi ve kategoriyi otomatik doldurur. Kaydetmeden önce onaylarsın.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 14),
          if (_busy) ...[
            const LinearProgressIndicator(),
            const SizedBox(height: 8),
            if (_status != null) Text(_status!),
          ] else
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () => _pick(ImageSource.camera),
                    icon: const Icon(Icons.photo_camera_outlined),
                    label: const Text('Kamerayla çek'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _pick(ImageSource.gallery),
                    icon: const Icon(Icons.photo_library_outlined),
                    label: const Text('Galeriden seç'),
                  ),
                ),
              ],
            ),
          const SizedBox(height: 8),
          Text(
            'En fazla 5 MB; JPG, PNG veya WebP.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _ReceiptConfirmDialog extends StatefulWidget {
  const _ReceiptConfirmDialog(
      {required this.candidate, required this.categories});

  final ReceiptCandidate candidate;
  final List<Category> categories;

  @override
  State<_ReceiptConfirmDialog> createState() => _ReceiptConfirmDialogState();
}

class _ReceiptConfirmDialogState extends State<_ReceiptConfirmDialog> {
  late final TextEditingController _amount;
  late final TextEditingController _merchant;
  late final TextEditingController _description;
  String? _categoryId;
  DateTime _date = DateTime.now();
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final candidate = widget.candidate;
    _amount = TextEditingController(
        text: candidate.amount.replaceAll('.', ','));
    _merchant =
        TextEditingController(text: candidate.merchant ?? '');
    _description =
        TextEditingController(text: candidate.description);
    _categoryId = candidate.categoryId;
    try {
      _date = DateTime.parse(candidate.occurredAt).toLocal();
    } catch (_) {}
  }

  @override
  void dispose() {
    _amount.dispose();
    _merchant.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final normalized = parseMoneyInput(_amount.text);
    if (normalized == null) {
      showSnack(context, 'Tutarı kontrol eder misin? (örn. 1.250,50)',
          error: true);
      return;
    }
    if (_merchant.text.trim().isEmpty) {
      showSnack(context, 'Market/işletme adını yaz.', error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      await context.read<AuthStore>().api.createTransaction({
        'amount': normalized,
        'type': 'expense',
        'category_id': _categoryId,
        'merchant': _merchant.text.trim(),
        'description': _description.text.trim().isEmpty
            ? null
            : _description.text.trim(),
        'occurred_at': _date.toUtc().toIso8601String(),
        'source': 'receipt_ocr',
        'receipt_image_url': widget.candidate.receiptImageUrl,
        'raw_ocr_data': widget.candidate.rawOcrData,
      });
      if (mounted) {
        Navigator.of(context).pop(true);
        showSnack(context, 'Fiş kaydedildi.');
      }
    } on ApiError catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final candidate = widget.candidate;
    return AlertDialog(
      title: const Text('Fişi onayla'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (candidate.items.isNotEmpty) ...[
              Text('Kalemler (${candidate.items.length})',
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              for (final item in candidate.items.take(6))
                Text(
                  '• ${item.name}${item.amount != null ? ' — ${formatAmount(item.amount!)}' : ''}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              const SizedBox(height: 12),
            ],
            TextFormField(
              controller: _amount,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                labelText: 'Tutar (₺)',
                prefixIcon: Icon(Icons.payments_outlined),
              ),
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _merchant,
              decoration: const InputDecoration(
                labelText: 'Market / işletme',
                prefixIcon: Icon(Icons.store_outlined),
              ),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              initialValue: _categoryId,
              decoration: const InputDecoration(
                labelText: 'Kategori',
                prefixIcon: Icon(Icons.category_outlined),
              ),
              items: [
                const DropdownMenuItem(
                    child: Text('Kategori yok')),
                for (final category in widget.categories)
                  DropdownMenuItem(
                    value: category.id,
                    child: Text(category.name),
                  ),
              ],
              onChanged: (value) =>
                  setState(() => _categoryId = value),
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _description,
              decoration: const InputDecoration(
                labelText: 'Açıklama (isteğe bağlı)',
                prefixIcon: Icon(Icons.notes_outlined),
              ),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: _date,
                  firstDate: DateTime(2020),
                  lastDate: DateTime.now(),
                  helpText: 'Fiş tarihi',
                );
                if (picked != null) {
                  setState(() => _date = picked);
                }
              },
              icon: const Icon(Icons.calendar_today_outlined),
              label: Text('Tarih: ${formatPickedDate(_date)}'),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(false),
          child: const Text('Vazgeç'),
        ),
        FilledButton(
          onPressed: _busy ? null : _save,
          child: _busy
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('Kaydet'),
        ),
      ],
    );
  }
}
