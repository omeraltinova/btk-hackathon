import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import 'package:cuzdan_kocu/core/format/date_format.dart';
import 'package:cuzdan_kocu/core/format/money.dart';
import 'package:cuzdan_kocu/core/handoff/chat_handoff.dart';
import 'package:cuzdan_kocu/core/models/finance_models.dart';
import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/core/widgets/feedback.dart';
import 'package:cuzdan_kocu/core/widgets/receipt_tape.dart';
import 'package:cuzdan_kocu/core/widgets/stamp_label.dart';
import 'package:cuzdan_kocu/features/transactions/application/transaction_rules.dart';
import 'package:cuzdan_kocu/features/transactions/application/transactions_controller.dart';
import 'package:cuzdan_kocu/features/transactions/presentation/receipt_confirm_sheet.dart';
import 'package:cuzdan_kocu/features/transactions/presentation/transaction_form_parts.dart';

/// Receipt scanning (`Fiş tara` on the web). Pick a photo, parse it, then confirm
/// in the review sheet. Nothing is saved without that confirmation.
class ReceiptEntryPanel extends ConsumerStatefulWidget {
  const ReceiptEntryPanel({super.key});

  @override
  ConsumerState<ReceiptEntryPanel> createState() => _ReceiptEntryPanelState();
}

class _ReceiptEntryPanelState extends ConsumerState<ReceiptEntryPanel> {
  final ImagePicker _picker = ImagePicker();
  Uint8List? _imageBytes;
  ReceiptCandidate? _candidate;
  Transaction? _lastConfirmed;
  String? _error;
  bool _isUploading = false;

  @override
  Widget build(BuildContext context) {
    final candidate = _candidate;
    final saved = _lastConfirmed;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (saved != null) ...<Widget>[
          _SavedBanner(
            transaction: saved,
            onAskCoach: () => _askCoach(saved),
            onDismiss: () => setState(() => _lastConfirmed = null),
          ),
          const SizedBox(height: 14),
        ],
        _DropZone(isUploading: _isUploading, onTap: _isUploading ? null : _chooseAndUpload),
        if (_error case final message?) ...<Widget>[
          const SizedBox(height: 14),
          FormErrorNote(message: message),
        ],
        const SizedBox(height: 14),
        if (candidate == null)
          const _PlaceholderTape()
        else
          _CandidateTape(candidate: candidate, onOpen: _openConfirm),
        const SizedBox(height: 14),
        const _PrivacyNote(),
      ],
    );
  }

  void _reject(String message) => setState(() => _error = message);

  Future<void> _chooseAndUpload() async {
    final source = await _chooseSource();
    if (source == null || !mounted) return;
    final picked = await _pickImage(source);
    if (picked == null || !mounted) return;
    final contentType = receiptContentType(picked.bytes);
    if (contentType == null) {
      _reject('Yalnızca JPG, PNG veya WEBP fişi yükleyebilirsin.');
      return;
    }
    if (picked.bytes.length > receiptMaxBytes) {
      _reject('Fiş dosyası en fazla 5 MB olmalı.');
      return;
    }

    setState(() {
      _error = null;
      _isUploading = true;
    });
    final ReceiptCandidate candidate;
    try {
      candidate = await ref
          .read(transactionsRepositoryProvider)
          .uploadReceipt(bytes: picked.bytes, filename: picked.name, contentType: contentType);
    } on Exception catch (error) {
      if (mounted) {
        setState(() {
          _isUploading = false;
          _error = transactionErrorText(
            error,
            'Fiş okunamadı, daha net bir fotoğrafla tekrar dener misin?',
          );
        });
      }
      return;
    }
    if (!mounted) return;
    setState(() {
      _isUploading = false;
      _candidate = candidate;
      _imageBytes = picked.bytes;
    });
    await _openConfirm();
  }

  Future<ImageSource?> _chooseSource() {
    final hasCamera =
        defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
    return showModalBottomSheet<ImageSource>(
      context: context,
      useRootNavigator: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (hasCamera)
              ListTile(
                leading: const Icon(Icons.photo_camera_outlined),
                title: const Text('Kameradan çek'),
                onTap: () => Navigator.of(sheetContext).pop(ImageSource.camera),
              ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Galeriden seç'),
              onTap: () => Navigator.of(sheetContext).pop(ImageSource.gallery),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Future<({String name, Uint8List bytes})?> _pickImage(ImageSource source) async {
    try {
      final file = await _picker.pickImage(source: source);
      if (file == null) return null;
      final bytes = await file.readAsBytes();
      return (name: file.name, bytes: bytes);
    } on Exception {
      if (mounted) _reject('Fiş görseli seçilemedi, tekrar dener misin?');
      return null;
    }
  }

  Future<void> _openConfirm() async {
    final candidate = _candidate;
    final bytes = _imageBytes;
    if (candidate == null || bytes == null) return;
    final created = await showReceiptConfirmSheet(context, candidate: candidate, imageBytes: bytes);
    if (created == null || !mounted) return;
    setState(() {
      _candidate = null;
      _imageBytes = null;
      _lastConfirmed = created;
    });
    showAppMessage(context, 'Fiş işleme dönüştü.');
  }

  void _askCoach(Transaction transaction) {
    final merchant = transaction.merchant?.trim();
    final message = merchant == null || merchant.isEmpty
        ? 'Bu ay markete ne kadar harcadım?'
        : "$merchant'a bu ay ne kadar harcadım?";
    ref.read(pendingChatMessageProvider.notifier).queue(message);
    context.go('/chat');
  }
}

class _DropZone extends StatelessWidget {
  const _DropZone({required this.isUploading, required this.onTap});

  final bool isUploading;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(palette.radiusLarge),
      child: InkWell(
        onTap: onTap,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: palette.secondary.withValues(alpha: 0.45),
            borderRadius: BorderRadius.circular(palette.radiusLarge),
            border: Border.all(color: palette.primary.withValues(alpha: 0.55)),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 26, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: palette.primary,
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: SizedBox(
                    width: 68,
                    height: 68,
                    child: Center(
                      child: isUploading
                          ? CircularProgressIndicator(
                              strokeWidth: 3,
                              color: palette.primaryForeground,
                            )
                          : Icon(
                              Icons.cloud_upload_outlined,
                              size: 32,
                              color: palette.primaryForeground,
                            ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Fişi masaya bırak',
                  textAlign: TextAlign.center,
                  style: textTheme.headlineSmall,
                ),
                const SizedBox(height: 6),
                Text(
                  'JPG, PNG veya WEBP. Maksimum 5 MB.',
                  textAlign: TextAlign.center,
                  style: textTheme.bodyMedium?.copyWith(color: palette.mutedForeground),
                ),
                const SizedBox(height: 14),
                StampLabel(isUploading ? 'OCR okunuyor' : 'Görsel seç', tilt: false),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CandidateTape extends StatelessWidget {
  const _CandidateTape({required this.candidate, required this.onOpen});

  final ReceiptCandidate candidate;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    return ReceiptTape(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'OCR ÖNİZLEME',
            style: textTheme.labelSmall?.copyWith(color: palette.mutedForeground),
          ),
          const SizedBox(height: 6),
          Text('Fiş adayı hazır', style: textTheme.headlineSmall),
          const SizedBox(height: 14),
          Text(candidate.merchant ?? 'Fişten aktarılan gider', style: textTheme.titleLarge),
          const SizedBox(height: 6),
          Text(
            Money.formatApi(candidate.amount),
            style: textTheme.displaySmall?.copyWith(color: palette.primary),
          ),
          const SizedBox(height: 6),
          Text(
            '${candidate.categoryName ?? 'Kategorisiz'} / ${formatApiDate(candidate.occurredAt)}',
            style: textTheme.bodyMedium?.copyWith(color: palette.mutedForeground),
          ),
          const SizedBox(height: 14),
          OutlinedButton(
            onPressed: onOpen,
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text('Önizlemeyi aç'),
                SizedBox(width: 8),
                Icon(Icons.arrow_forward, size: 16),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PlaceholderTape extends StatelessWidget {
  const _PlaceholderTape();

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    return ReceiptTape(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'OCR ÖNİZLEME',
            style: textTheme.labelSmall?.copyWith(color: palette.mutedForeground),
          ),
          const SizedBox(height: 6),
          Text('OCR sonucu bekleniyor', style: textTheme.headlineSmall),
          const SizedBox(height: 14),
          Text('Henüz fiş yüklenmedi', style: textTheme.titleLarge),
          const SizedBox(height: 6),
          Text(
            'Fiş yüklendiğinde veritabanına yazılmadan önce gerçek OCR sonucu burada görünecek.',
            style: textTheme.bodyMedium?.copyWith(color: palette.mutedForeground),
          ),
        ],
      ),
    );
  }
}

class _SavedBanner extends StatelessWidget {
  const _SavedBanner({
    required this.transaction,
    required this.onAskCoach,
    required this.onDismiss,
  });

  final Transaction transaction;
  final VoidCallback onAskCoach;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.primary.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(palette.radius),
        border: Border.all(color: palette.primary.withValues(alpha: 0.4)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 4, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(Icons.check_circle_outline, color: palette.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text('Fiş işleme dönüştü.', style: textTheme.titleMedium),
                      Text(
                        '${transaction.merchant ?? 'Fiş'} · ${Money.formatApi(transaction.amount)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Bildirimi kapat',
                  onPressed: onDismiss,
                  icon: const Icon(Icons.close, size: 18),
                ),
              ],
            ),
            Align(
              alignment: Alignment.centerRight,
              child: OutlinedButton.icon(
                onPressed: onAskCoach,
                icon: const Icon(Icons.chat_bubble_outline, size: 16),
                label: const Text('Koça sor'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PrivacyNote extends StatelessWidget {
  const _PrivacyNote();

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.primary.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(palette.radius),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: <Widget>[
            Icon(Icons.check_circle_outline, size: 18, color: palette.foreground),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Kullanıcı onayı olmadan işlem yazılmaz.',
                style: Theme.of(context).textTheme.labelMedium?.copyWith(color: palette.foreground),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
