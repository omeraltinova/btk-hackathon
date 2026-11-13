import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/format/tr_format.dart';
import '../../core/theme/app_colors.dart';
import '../../core/config.dart';
import '../../data/api_client.dart';
import '../../data/models/transaction.dart';
import '../../providers/data_providers.dart';
import '../../providers/providers.dart';
import '../../widgets/common.dart';

/// Fişlerim: camera / gallery receipt upload → Vision OCR candidate →
/// confirm dialog with line items → materialize into a transaction.
class ReceiptsScreen extends ConsumerStatefulWidget {
  const ReceiptsScreen({super.key});

  @override
  ConsumerState<ReceiptsScreen> createState() => _ReceiptsScreenState();
}

class _ReceiptsScreenState extends ConsumerState<ReceiptsScreen> {
  bool _uploading = false;
  final ImagePicker _picker = ImagePicker();

  Future<void> _upload(ImageSource source) async {
    if (_uploading) return;
    try {
      final XFile? file = await _picker.pickImage(
        source: source,
        maxWidth: 1800,
        imageQuality: 88,
      );
      if (file == null) return;
      final Uint8List bytes = await file.readAsBytes();
      if (bytes.length > kMaxReceiptBytes) {
        if (mounted) showToast(context, 'Maks 5 MB', error: true);
        return;
      }
      setState(() => _uploading = true);
      final ReceiptCandidate candidate = await ref.read(receiptRepoProvider).upload(
            bytes,
            file.name,
            'image/jpeg',
          );
      if (!mounted) return;
      setState(() => _uploading = false);
      await _showConfirm(candidate);
    } on ApiException catch (e) {
      if (mounted) {
        setState(() => _uploading = false);
        showToast(context, e.detail, error: true);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _uploading = false);
        showToast(context, 'Fiş yüklenemedi, tekrar dener misin?', error: true);
      }
    }
  }

  Future<void> _showConfirm(ReceiptCandidate candidate) async {
    final List<Category> categories =
        ref.read(categoriesProvider).valueOrNull ?? const <Category>[];
    String? categoryId = candidate.categoryId;

    final bool? confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext context) => StatefulBuilder(
        builder: (BuildContext context, void Function(void Function()) setSheetState) =>
            Container(
          decoration: BoxDecoration(
            color: context.palette.card,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Fişi onayla',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: context.palette.foreground,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(false),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  Text(
                    'Koç fişi okudu; bilgileri kontrol edip onayla.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: context.palette.mutedForeground,
                    ),
                  ),
                  const SizedBox(height: 14),
                  _ConfirmRow(
                    label: 'Satıcı',
                    value: candidate.merchant ?? 'Bilinmiyor',
                  ),
                  _ConfirmRow(
                    label: 'Tutar',
                    value: TrFormat.money(candidate.amount),
                    bold: true,
                  ),
                  _ConfirmRow(
                    label: 'Tarih',
                    value: TrFormat.date(DateTime.parse(candidate.occurredAt)),
                  ),
                  if (candidate.confidence.isNotEmpty)
                    _ConfirmRow(label: 'Güven', value: candidate.confidence),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: categoryId,
                    decoration: InputDecoration(
                      labelText: 'Kategori${candidate.categoryName != null ? ' (öneri: ${candidate.categoryName})' : ''}',
                      prefixIcon: const Icon(Icons.category_outlined, size: 20),
                    ),
                    items: [
                      const DropdownMenuItem<String>(value: null, child: Text('Kategori seçilmedi')),
                      for (final Category c in categories)
                        DropdownMenuItem<String>(value: c.id, child: Text(c.name)),
                    ],
                    onChanged: (String? v) => setSheetState(() => categoryId = v),
                  ),
                  if (candidate.items.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    SectionHeader(title: 'Kalemler'),
                    ...candidate.items.take(8).map(
                          (ReceiptItem item) => Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    item.name,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      color: context.palette.foreground,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                Text(
                                  item.amount == null ? '' : TrFormat.money(item.amount!),
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: context.palette.mutedForeground,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    if (candidate.items.length > 8)
                      Text(
                        '+ ${candidate.items.length - 8} kalem daha',
                        style: TextStyle(
                          fontSize: 11,
                          color: context.palette.mutedForeground,
                        ),
                      ),
                  ],
                  const SizedBox(height: 18),
                  FilledButton(
                    onPressed: () => Navigator.of(context).pop(true),
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                    child: const Text('Onayla ve işlem olarak ekle'),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(false),
                    child: const Text('Vazgeç'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    if (confirmed != true) return;
    try {
      await ref.read(receiptRepoProvider).materialize(candidate, categoryId: categoryId);
      bumpDataVersion(ref);
      if (mounted) showToast(context, 'Fiş işlendi, panel güncellendi');
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.detail, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final LedgerPalette p = context.palette;
    return Scaffold(
      backgroundColor: p.background,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          HardShadowCard(
            color: p.accent.withValues(alpha: 0.22),
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.document_scanner_outlined, size: 18, color: p.onAccent),
                    const SizedBox(width: 8),
                    Text(
                      'Fiş tarama',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.2,
                        color: p.onAccent,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Fişini fotoğrafla, koçun okusun',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: p.foreground,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Migros, A101, BİM fişlerini çek; koçun tutarı, satıcıyı ve '
                  'kategoriye otomatik ayırır. Manuel girişten 10 kat hızlı.',
                  style: TextStyle(fontSize: 12.5, color: p.mutedForeground, height: 1.45),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: _uploading ? null : () => _upload(ImageSource.camera),
                        icon: _uploading
                            ? SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2, color: p.onPrimary),
                              )
                            : const Icon(Icons.photo_camera, size: 18),
                        label: const Text('Fotoğraf çek'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _uploading ? null : () => _upload(ImageSource.gallery),
                        icon: const Icon(Icons.photo_library_outlined, size: 18),
                        label: const Text('Galeriden seç'),
                      ),
                    ),
                  ],
                ),
                if (_uploading) ...[
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2, color: p.primary),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        'Fiş okunuyor, bu 3-5 saniye sürer…',
                        style: TextStyle(fontSize: 12, color: p.mutedForeground),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          HardShadowCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SectionHeader(title: 'İpuçları'),
                _tip(p, 'Fişi düz bir zeminde, tam çerçevede çek.'),
                _tip(p, 'Tutar ve market adı net görünsün.'),
                _tip(p, 'Maks 5 MB; büyük fotoğraflar otomatik küçültülür.'),
                _tip(p, 'Okunamayan fişte koç manuel ekleme önerebilir.'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _tip(LedgerPalette p, String text) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Icon(Icons.check_circle_outline, size: 14, color: p.primary),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                text,
                style: TextStyle(fontSize: 12.5, color: p.mutedForeground, height: 1.4),
              ),
            ),
          ],
        ),
      );
}

class _ConfirmRow extends StatelessWidget {
  const _ConfirmRow({required this.label, required this.value, this.bold = false});

  final String label;
  final String value;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final LedgerPalette p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(fontSize: 13, color: p.mutedForeground)),
          Text(
            value,
            style: TextStyle(
              fontSize: bold ? 15 : 13,
              fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
              color: p.foreground,
            ),
          ),
        ],
      ),
    );
  }
}
