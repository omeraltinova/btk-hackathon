import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'package:cuzdan_kocu/core/auth/auth_controller.dart';
import 'package:cuzdan_kocu/core/format/date_format.dart';
import 'package:cuzdan_kocu/core/widgets/feedback.dart';
import 'package:cuzdan_kocu/features/account/data/account_export_repository.dart';
import 'package:cuzdan_kocu/features/account/presentation/account_format.dart';
import 'package:cuzdan_kocu/features/account/presentation/account_widgets.dart';

/// "Verim benim": downloads the full ZIP export and hands the file to the share sheet.
class AccountDataExportCard extends ConsumerStatefulWidget {
  const AccountDataExportCard({super.key});

  @override
  ConsumerState<AccountDataExportCard> createState() => _AccountDataExportCardState();
}

class _AccountDataExportCardState extends ConsumerState<AccountDataExportCard> {
  bool _isDownloading = false;

  Future<void> _download() async {
    final origin = _shareOrigin();
    final stamp = toApiDate(istanbulNow()).replaceAll('-', '');
    final fileName = 'cuzdan-kocu-verim-$stamp.zip';
    setState(() => _isDownloading = true);
    try {
      final bytes = await AccountExportRepository(ref.read(apiClientProvider)).downloadAllZip();
      final directory = await getTemporaryDirectory();
      final file = File('${directory.path}/$fileName');
      await file.writeAsBytes(bytes, flush: true);
      if (!mounted) return;
      setState(() => _isDownloading = false);
      showAppMessage(context, 'Verilerin indirildi.');
      await SharePlus.instance.share(
        ShareParams(
          files: <XFile>[XFile(file.path, mimeType: 'application/zip', name: fileName)],
          sharePositionOrigin: origin,
        ),
      );
    } on Object catch (error) {
      if (mounted) {
        showAppMessage(
          context,
          errorMessage(error, 'Verilerin indirilemedi, biraz sonra tekrar dener misin?'),
          isError: true,
        );
      }
    } finally {
      if (mounted && _isDownloading) setState(() => _isDownloading = false);
    }
  }

  /// Anchor for the share sheet on iPad and Mac.
  Rect? _shareOrigin() {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  @override
  Widget build(BuildContext context) {
    return AccountPanel(
      stamp: 'VERİM BENİM',
      title: 'Verilerimi indir',
      description:
          'Tüm işlemlerini, aboneliklerini ve hedeflerini tek ZIP içinde dışa aktarabilirsin. '
          'Excel uyumlu CSV, Türkçe karakterler korunur.',
      action: FilledButton.icon(
        onPressed: _isDownloading ? null : _download,
        icon: _isDownloading
            ? const AccountButtonSpinner()
            : const Icon(Icons.download_outlined, size: 18),
        label: Text(_isDownloading ? 'Hazırlanıyor...' : 'Verilerimi indir (ZIP)'),
      ),
    );
  }
}
