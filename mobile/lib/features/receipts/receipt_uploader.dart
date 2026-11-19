import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/format.dart';
import '../../../data/api_client.dart';
import '../../../data/local_state.dart';
import '../../../data/models.dart';
import '../../../data/services.dart';
import '../../../data/session.dart';
import '../../../shared/widgets.dart';
import '../receipts/receipt_confirm_dialog.dart';

/// Receipt upload + OCR confirmation flow (mobile port of ReceiptUploader.tsx).
///
/// The web uses drag & drop only; the mobile adaptation offers camera and
/// gallery — same 5 MB / JPG-PNG-WEBP rules and the same confirm-before-write
/// contract ("Kullanıcı onayı olmadan işlem yazılmaz").
class ReceiptUploader extends ConsumerStatefulWidget {
  final bool compact;
  final bool showHistory;
  final void Function(Transaction transaction)? onConfirmed;
  final Future<XFile?> Function(ImageSource source)? pickImage;

  const ReceiptUploader({
    super.key,
    this.compact = false,
    this.showHistory = false,
    this.onConfirmed,
    this.pickImage,
  });

  @override
  ConsumerState<ReceiptUploader> createState() => _ReceiptUploaderState();
}

class _ReceiptUploaderState extends ConsumerState<ReceiptUploader> {
  List<Category> _categories = [];
  ReceiptCandidate? _candidate;
  Uint8List? _localBytes;
  bool _uploading = false;
  String? _error;
  Transaction? _lastConfirmed;
  List<Transaction> _history = [];
  bool _historyLoading = false;
  int _profileGeneration = 0;
  NavigatorState? _confirmNavigator;
  ModalRoute<dynamic>? _confirmRoute;
  NavigatorState? _pickerNavigator;
  ModalRoute<dynamic>? _pickerRoute;

  @override
  void initState() {
    super.initState();
    ref.listenManual(
      sessionProvider.select((s) => s.activeProfileUser?.id ?? s.user?.id),
      (oldId, newId) {
        if (oldId != newId) {
          _profileGeneration++;
          _closeConfirm();
          _closePicker();
          setState(() {
            _categories = [];
            _candidate = null;
            _localBytes = null;
            _lastConfirmed = null;
            _history = [];
            _historyLoading = false;
            _uploading = false;
            _error = null;
          });
          _load();
        }
      },
    );
    _load();
  }

  @override
  void dispose() {
    _closeConfirm();
    _closePicker();
    super.dispose();
  }

  void _closeConfirm() {
    final navigator = _confirmNavigator;
    final route = _confirmRoute;
    _confirmNavigator = null;
    _confirmRoute = null;
    if (navigator != null && route != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (navigator.mounted && route.isActive) navigator.removeRoute(route);
      });
    }
  }

  void _closePicker() {
    final navigator = _pickerNavigator;
    final route = _pickerRoute;
    _pickerNavigator = null;
    _pickerRoute = null;
    if (navigator != null && route != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (navigator.mounted && route.isActive) navigator.removeRoute(route);
      });
    }
  }

  Future<void> _load() async {
    final generation = _profileGeneration;
    try {
      final categories = await ref.read(categoryServiceProvider).list();
      if (mounted && generation == _profileGeneration) {
        setState(() => _categories = categories);
      }
    } catch (_) {
      // Categories load failure keeps the flow usable; confirm dialog
      // simply offers no suggestions.
    }
    if (mounted && generation == _profileGeneration && widget.showHistory) {
      await _loadHistory();
    }
  }

  Future<void> _loadHistory() async {
    if (!mounted) return;
    final generation = _profileGeneration;
    setState(() => _historyLoading = true);
    try {
      final transactions = await ref
          .read(transactionServiceProvider)
          .list(limit: 100);
      if (mounted && generation == _profileGeneration) {
        setState(() {
          _history = transactions
              .where((t) => t.source == 'receipt_ocr')
              .toList();
        });
      }
    } catch (_) {
      // History is non-critical.
    } finally {
      if (mounted && generation == _profileGeneration) {
        setState(() => _historyLoading = false);
      }
    }
  }

  Future<void> _pick(ImageSource source) async {
    if (!mounted) return;
    final generation = _profileGeneration;
    setState(() => _error = null);
    try {
      final picked = widget.pickImage != null
          ? await widget.pickImage!(source)
          : await ImagePicker().pickImage(source: source, imageQuality: 90);
      if (picked == null || !mounted || generation != _profileGeneration) {
        return;
      }
      final bytes = await picked.readAsBytes();
      if (!mounted || generation != _profileGeneration) return;
      if (bytes.length > 5 * 1024 * 1024) {
        setState(() => _error = 'Fiş dosyası en fazla 5 MB olmalı.');
        return;
      }
      final ext = picked.name.split('.').last.toLowerCase();
      const allowed = ['jpg', 'jpeg', 'png', 'webp'];
      if (!allowed.contains(ext)) {
        setState(
          () => _error = 'Yalnızca JPG, PNG veya WEBP fişi yükleyebilirsin.',
        );
        return;
      }
      final contentType = ext == 'jpg' || ext == 'jpeg'
          ? 'image/jpeg'
          : ext == 'png'
          ? 'image/png'
          : 'image/webp';
      await _upload(bytes, picked.name, contentType);
    } catch (_) {
      if (mounted && generation == _profileGeneration) {
        setState(() => _error = 'Fiş görseli okunamadı.');
      }
    }
  }

  Future<void> _upload(
    Uint8List bytes,
    String filename,
    String contentType,
  ) async {
    final generation = _profileGeneration;
    setState(() {
      _uploading = true;
      _error = null;
      _candidate = null;
      _lastConfirmed = null;
    });
    try {
      final candidate = await ref
          .read(receiptServiceProvider)
          .upload(bytes, filename, contentType);
      if (mounted && generation == _profileGeneration) {
        setState(() {
          _candidate = candidate;
          _localBytes = bytes;
        });
        _openConfirm();
      }
    } catch (e) {
      if (mounted && generation == _profileGeneration) {
        setState(
          () => _error = e is ApiException
              ? e.detail
              : 'Fiş okunamadı, daha net bir fotoğrafla tekrar dener misin?',
        );
      }
    } finally {
      if (mounted && generation == _profileGeneration) {
        setState(() => _uploading = false);
      }
    }
  }

  void _openConfirm() {
    final candidate = _candidate;
    if (candidate == null) return;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        _confirmNavigator = Navigator.of(dialogContext);
        _confirmRoute = ModalRoute.of(dialogContext);
        return ReceiptConfirmDialog(
          candidate: candidate,
          categories: _categories,
          localPreview: _localBytes,
          onConfirmed: (transaction) {
            if (!mounted) return;
            setState(() {
              _lastConfirmed = transaction;
              _candidate = null;
              _localBytes = null;
            });
            widget.onConfirmed?.call(transaction);
            if (widget.showHistory) _loadHistory();
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Upload zone.
        InkWell(
          onTap: _uploading ? null : _pickSheet,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: scheme.outline),
              color: scheme.surface,
            ),
            child: Column(
              children: [
                Icon(
                  Icons.receipt_long_outlined,
                  size: 30,
                  color: scheme.primary,
                ),
                const SizedBox(height: 8),
                Text(
                  'Fiş fotoğrafı ekle',
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    color: scheme.onSurface,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Kameradan çek veya galeriden seç. En fazla 5 MB.',
                  style: TextStyle(
                    fontSize: 12,
                    color: scheme.onSurface.withValues(alpha: 0.55),
                  ),
                ),
                const SizedBox(height: 10),
                _uploading
                    ? Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                          const SizedBox(width: 8),
                          StampChip('OCR okunuyor'),
                        ],
                      )
                    : const StampChip('Görsel seç'),
              ],
            ),
          ),
        ),
        if (_error != null) ...[
          const SizedBox(height: 10),
          ErrorBanner(message: _error!),
        ],
        const SizedBox(height: 12),
        // OCR preview tape.
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: scheme.outline),
            color: scheme.surfaceContainerHighest.withValues(alpha: 0.35),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Eyebrow('OCR önizleme'),
              const SizedBox(height: 6),
              if (_candidate != null) ...[
                Text(
                  'Fiş adayı hazır',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: scheme.onSurface,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _candidate!.merchant ?? 'Fişten aktarılan gider',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                Text(
                  formatKurus(amountToKurus(_candidate!.amount)),
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    color: scheme.primary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${_candidate!.categoryName ?? 'Kategori'} / ${formatDateTr(_candidate!.occurredAt)}',
                  style: TextStyle(
                    fontSize: 12,
                    color: scheme.onSurface.withValues(alpha: 0.6),
                  ),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: _openConfirm,
                  icon: const Icon(Icons.fact_check_outlined, size: 18),
                  label: const Text('Önizlemeyi aç'),
                ),
              ] else if (_uploading) ...[
                Text(
                  'OCR sonucu bekleniyor',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: scheme.onSurface.withValues(alpha: 0.7),
                  ),
                ),
              ] else ...[
                Text(
                  'Henüz fiş yüklenmedi',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: scheme.onSurface.withValues(alpha: 0.7),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Fiş yüklendiğinde veritabanına yazılmadan önce gerçek OCR sonucu burada görünür.',
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.4,
                    color: scheme.onSurface.withValues(alpha: 0.55),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Icon(
              Icons.verified_user_outlined,
              size: 14,
              color: scheme.onSurface.withValues(alpha: 0.5),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                'Kullanıcı onayı olmadan işlem yazılmaz.',
                style: TextStyle(
                  fontSize: 11.5,
                  color: scheme.onSurface.withValues(alpha: 0.5),
                ),
              ),
            ),
          ],
        ),
        if (_lastConfirmed != null) ...[
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              color: scheme.primary.withValues(alpha: 0.08),
              border: Border.all(color: scheme.primary.withValues(alpha: 0.4)),
            ),
            child: Row(
              children: [
                Icon(Icons.check_circle_outline, color: scheme.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Fiş işleme dönüştü.',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        '${_lastConfirmed!.merchant ?? 'Fiş'} · ${formatTransactionAmount(_lastConfirmed!.amount, _lastConfirmed!.type)}',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: () {
                    final merchant = _lastConfirmed!.merchant;
                    ref
                        .read(pendingChatMessageProvider.notifier)
                        .setPendingChatMessage(
                          source: 'dashboard',
                          title: merchant != null
                              ? '$merchant harcaması'
                              : 'Fiş harcaması',
                          startNew: true,
                          message: merchant != null
                              ? "$merchant'a bu ay ne kadar harcadım?"
                              : 'Bu ay markete ne kadar harcadım?',
                        );
                    context.push('/chat');
                  },
                  child: const Text('Koça sor'),
                ),
              ],
            ),
          ),
        ],
        if (widget.showHistory) ...[
          const SizedBox(height: 20),
          const Eyebrow('Fiş geçmişi'),
          const SizedBox(height: 6),
          Text(
            'Onaylanan fişler',
            style: TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w800,
              color: scheme.onSurface,
            ),
          ),
          const SizedBox(height: 10),
          if (_historyLoading)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(12),
                child: Text('Fiş geçmişi yükleniyor...'),
              ),
            )
          else if (_history.isEmpty)
            const EmptyState(
              title: 'Henüz onaylanan fiş yok',
              description:
                  'İlk fişi onayladığında burada veritabanından gelen işlem kaydı görünecek.',
            )
          else
            ..._history.map((tx) {
              final category = _categories
                  .where((c) => c.id == tx.categoryId)
                  .firstOrNull;
              return ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  tx.merchant ?? tx.description ?? 'Fiş kaydı',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  '${category?.name ?? 'Kategorisiz'} / ${formatDateTr(tx.occurredAt)}',
                ),
                trailing: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      formatTransactionAmount(tx.amount, tx.type),
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    StampChip('Fiş OCR'),
                  ],
                ),
              );
            }),
        ],
      ],
    );
  }

  void _pickSheet() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        _pickerNavigator = Navigator.of(sheetContext);
        _pickerRoute = ModalRoute.of(sheetContext);
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.photo_camera_outlined),
                title: const Text('Kameradan çek'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _pick(ImageSource.camera);
                },
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_outlined),
                title: const Text('Galeriden seç'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _pick(ImageSource.gallery);
                },
              ),
            ],
          ),
        );
      },
    );
  }
}
