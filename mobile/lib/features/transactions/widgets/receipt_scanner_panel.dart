import 'dart:typed_data';

import 'package:cuzdan_kocu/core/network/api_error.dart';
import 'package:cuzdan_kocu/core/theme/app_colors.dart';
import 'package:cuzdan_kocu/core/utils/format.dart';
import 'package:cuzdan_kocu/core/widgets/app_toast.dart';
import 'package:cuzdan_kocu/core/widgets/ledger_surfaces.dart';
import 'package:cuzdan_kocu/features/transactions/widgets/receipt_confirm_sheet.dart';
import 'package:cuzdan_kocu/models/finance_models.dart';
import 'package:cuzdan_kocu/models/receipt_models.dart';
import 'package:cuzdan_kocu/state/core_providers.dart';
import 'package:cuzdan_kocu/state/dashboard_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

const int _maxReceiptBytes = 5 * 1024 * 1024;

String? _mimeForFilename(String filename) {
  final lower = filename.toLowerCase();
  if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) return 'image/jpeg';
  if (lower.endsWith('.png')) return 'image/png';
  if (lower.endsWith('.webp')) return 'image/webp';
  return null;
}

/// Mobile-first Receipt Scanner panel with Camera + Gallery capture, 5 MB/MIME
/// validation, OCR preview card, confirm bottom sheet, and "Koça sor" handoff.
class ReceiptScannerPanel extends ConsumerStatefulWidget {
  const ReceiptScannerPanel({super.key});

  @override
  ConsumerState<ReceiptScannerPanel> createState() =>
      _ReceiptScannerPanelState();
}

class _ReceiptScannerPanelState extends ConsumerState<ReceiptScannerPanel> {
  final ImagePicker _picker = ImagePicker();
  bool _isUploading = false;
  String? _error;
  ReceiptCandidateModel? _candidate;
  Uint8List? _previewBytes;
  TransactionModel? _lastConfirmed;

  Future<void> _pickAndUpload(ImageSource source) async {
    setState(() => _error = null);
    XFile? picked;
    try {
      picked = await _picker.pickImage(
        source: source,
        maxWidth: 2048,
        imageQuality: 90,
      );
    } catch (_) {
      setState(
        () => _error = 'Görsel seçilemedi. Kamera/galeri iznini kontrol et.',
      );
      return;
    }
    if (picked == null) return;

    final bytes = await picked.readAsBytes();
    if (bytes.length > _maxReceiptBytes) {
      setState(() => _error = 'Fiş dosyası en fazla 5 MB olmalı.');
      return;
    }

    final mime =
        picked.mimeType ?? _mimeForFilename(picked.name) ?? 'image/jpeg';
    if (mime != 'image/jpeg' && mime != 'image/png' && mime != 'image/webp') {
      setState(
        () => _error = 'Yalnızca JPG, PNG veya WEBP fişi yükleyebilirsin.',
      );
      return;
    }

    setState(() {
      _isUploading = true;
      _error = null;
    });

    try {
      final raw = await ref
          .read(apiClientProvider)
          .postMultipart(
            '/api/receipts/upload',
            fieldName: 'file',
            bytes: bytes,
            filename: picked.name.isNotEmpty ? picked.name : 'fis.jpg',
            contentType: mime,
          );
      final candidate = ReceiptCandidateModel.fromJson(
        raw as Map<String, dynamic>,
      );
      setState(() {
        _isUploading = false;
        _candidate = candidate;
        _previewBytes = bytes;
      });
      await _openConfirmSheet();
    } on ApiError catch (err) {
      setState(() {
        _isUploading = false;
        _error = err.detail;
      });
    } catch (_) {
      setState(() {
        _isUploading = false;
        _error = 'Fiş okunamadı, daha net bir fotoğrafla tekrar dener misin?';
      });
    }
  }

  Future<void> _openConfirmSheet() async {
    final cand = _candidate;
    if (cand == null || !mounted) return;
    final categories = ref.read(dashboardProvider).categories;
    final confirmed = await showModalBottomSheet<TransactionModel>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ReceiptConfirmSheet(
        candidate: cand,
        categories: categories,
        previewBytes: _previewBytes,
      ),
    );
    if (confirmed != null && mounted) {
      setState(() {
        _lastConfirmed = confirmed;
        _candidate = null;
        _previewBytes = null;
      });
      showAppToast(context, 'Fiş işleme dönüştü.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (_error != null) ...<Widget>[
          ErrorCallout(message: _error!),
          const SizedBox(height: 12),
        ],
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: c.background.withValues(alpha: 0.7),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: c.primary.withValues(alpha: 0.35),
              width: 1.4,
            ),
          ),
          child: Column(
            children: <Widget>[
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: c.primary,
                  shape: BoxShape.circle,
                ),
                child: _isUploading
                    ? Padding(
                        padding: const EdgeInsets.all(12),
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: c.primaryForeground,
                        ),
                      )
                    : Icon(
                        LucideIcons.upload,
                        size: 22,
                        color: c.primaryForeground,
                      ),
              ),
              const SizedBox(height: 10),
              Text(
                _isUploading ? 'OCR okunuyor...' : 'Fişi masaya bırak',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 4),
              Text(
                'JPG, PNG veya WEBP. Maksimum 5 MB.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 14),
              Row(
                children: <Widget>[
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _isUploading
                          ? null
                          : () => _pickAndUpload(ImageSource.camera),
                      icon: const Icon(LucideIcons.camera, size: 17),
                      label: const Text('Fotoğraf çek'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _isUploading
                          ? null
                          : () => _pickAndUpload(ImageSource.gallery),
                      icon: const Icon(LucideIcons.imagePlus, size: 17),
                      label: const Text('Görsel seç'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        ReceiptTapeCard(
          serrated: false,
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'OCR ÖNİZLEME',
                style: Theme.of(context).textTheme.labelSmall,
              ),
              const SizedBox(height: 6),
              if (_candidate == null) ...<Widget>[
                Text(
                  'OCR sonucu bekleniyor',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  'Fiş yüklendiğinde veritabanına yazılmadan önce gerçek OCR sonucu burada görünecek.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ] else ...<Widget>[
                Text(
                  'Fiş adayı hazır',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Text(
                  _candidate!.merchant ?? 'Fişten aktarılan gider',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                MoneyText(
                  formatKurus(amountToKurus(_candidate!.amount)),
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                Text(
                  '${_candidate!.categoryName ?? 'Kategorisiz'} / ${formatDateTR(_candidate!.occurredAt)}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _openConfirmSheet,
                    icon: const Icon(LucideIcons.circleCheck, size: 16),
                    label: const Text('Önizlemeyi aç'),
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  Icon(LucideIcons.circleCheck, size: 14, color: c.primary),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Kullanıcı onayı olmadan işlem yazılmaz.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        if (_lastConfirmed != null) ...<Widget>[
          const SizedBox(height: 12),
          LedgerCard(
            backgroundColor: c.primary.withValues(alpha: 0.09),
            borderColor: c.primary.withValues(alpha: 0.4),
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'Fiş işleme dönüştü.',
                            style: Theme.of(context).textTheme.titleSmall
                                ?.copyWith(color: c.primary),
                          ),
                          Text(
                            '${_lastConfirmed!.merchant ?? 'Fiş'} · ${formatKurus(amountToKurus(_lastConfirmed!.amount))}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: 'Bildirimi kapat',
                      onPressed: () => setState(() => _lastConfirmed = null),
                      icon: const Icon(LucideIcons.x, size: 16),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                FilledButton.tonalIcon(
                  style: FilledButton.styleFrom(
                    backgroundColor: c.secondary,
                    foregroundColor: c.secondaryForeground,
                  ),
                  onPressed: () async {
                    final m = _lastConfirmed!.merchant?.trim();
                    final store = ref.read(localStoreProvider);
                    await store.writePendingChatMessage(
                      message: (m != null && m.isNotEmpty)
                          ? "$m'a bu ay ne kadar harcadım?"
                          : 'Bu ay markete ne kadar harcadım?',
                      source: 'dashboard',
                      title: (m != null && m.isNotEmpty)
                          ? '$m harcaması'
                          : 'Fiş harcaması',
                      startNew: true,
                    );
                    await store.clearActiveConversationId();
                    if (context.mounted) context.go('/chat');
                  },
                  icon: const Icon(LucideIcons.messageSquareText, size: 15),
                  label: const Text('Koça sor'),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
