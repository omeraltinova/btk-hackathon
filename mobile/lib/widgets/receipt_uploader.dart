import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../core/api_client.dart';
import '../core/api_service.dart';
import '../core/formatters.dart';
import '../core/models.dart';

class ReceiptUploader extends StatefulWidget {
  const ReceiptUploader({super.key, required this.api, required this.categories, required this.onConfirmed});
  final ApiService api;
  final List<Category> categories;
  final void Function() onConfirmed;

  @override
  State<ReceiptUploader> createState() => _ReceiptUploaderState();
}

class _ReceiptUploaderState extends State<ReceiptUploader> {
  ReceiptCandidate? _candidate;
  // ignore: unused_field
  File? _file;
  bool _busy = false;
  String? _error;

  Future<void> _pick(ImageSource source) async {
    final picker = ImagePicker();
    final XFile? picked = await picker.pickImage(source: source, maxWidth: 1600, imageQuality: 85);
    if (picked == null) return;
    final file = File(picked.path);
    final sizeKb = await file.length() ~/ 1024;
    if (sizeKb > 5120) {
      setState(() => _error = 'Fiş dosyası en fazla 5 MB olmalı.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final cand = await widget.api.uploadReceipt(file);
      setState(() {
        _candidate = cand;
        _file = file;
      });
    } catch (e) {
      setState(() => _error = e is ApiException ? e.detail : 'Fiş okunamadı, daha net bir fotoğrafla tekrar dener misin?');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirm() async {
    final c = _candidate;
    if (c == null) return;
    setState(() => _busy = true);
    try {
      await widget.api.createTransaction({
        'amount': c.amount,
        'type': 'expense',
        'category_id': null,
        'merchant': c.merchant,
        'description': c.description,
        'occurred_at': c.occurredAt,
        'source': 'receipt_ocr',
        'receipt_image_url': c.receiptImageUrl,
        'raw_ocr_data': c.rawOcrData,
      });
      setState(() {
        _candidate = null;
        _file = null;
      });
      widget.onConfirmed();
    } catch (e) {
      setState(() => _error = e is ApiException ? e.detail : 'Fiş işleme yazılamadı.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(child: OutlinedButton.icon(onPressed: _busy ? null : () => _pick(ImageSource.gallery), icon: const Icon(Icons.photo), label: const Text('Galeri'))),
        const SizedBox(width: 12),
        Expanded(child: OutlinedButton.icon(onPressed: _busy ? null : () => _pick(ImageSource.camera), icon: const Icon(Icons.camera_alt), label: const Text('Kamera'))),
      ]),
      if (_busy) const Padding(padding: EdgeInsets.only(top: 12), child: LinearProgressIndicator()),
      if (_error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
      if (_candidate != null) ...[
        const SizedBox(height: 16),
        Text('Okunan fiş', style: Theme.of(context).textTheme.titleMedium),
        Text('${_candidate!.merchant ?? 'Bilinmeyen satıcı'} · ${formatTl(_candidate!.amount)}'),
        Text(formatDateTr(_candidate!.occurredAt)),
        FilledButton(onPressed: _busy ? null : _confirm, child: const Text('İşleme yaz')),
      ],
    ]);
  }
}
