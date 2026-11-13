import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'package:cuzdan_kocu/core/api/api_exception.dart';
import 'package:cuzdan_kocu/core/auth/auth_controller.dart';
import 'package:cuzdan_kocu/core/format/text_case.dart';
import 'package:cuzdan_kocu/core/models/chat_models.dart';
import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/core/widgets/cash_envelope.dart';
import 'package:cuzdan_kocu/core/widgets/feedback.dart';
import 'package:cuzdan_kocu/features/chat/application/chat_thread_mapper.dart';

const String _docxMime = 'application/vnd.openxmlformats-officedocument.wordprocessingml.document';
const String _fallbackFilename = 'rapor.docx';
const String _downloadFailure = 'Rapor indirilemedi.';

/// A monthly report from the Koç tab (web report card). The DOCX comes from the
/// authenticated download endpoint, is saved to a temp file and opened in the
/// share sheet.
class ChatReportCard extends ConsumerStatefulWidget {
  const ChatReportCard({super.key, required this.report});

  final ReportAttachment report;

  @override
  ConsumerState<ChatReportCard> createState() => _ChatReportCardState();
}

class _ChatReportCardState extends ConsumerState<ChatReportCard> {
  bool _downloading = false;

  Future<void> _download() async {
    if (_downloading) return;
    setState(() => _downloading = true);
    final report = widget.report;
    final filename = _safeFilename(report.filename);
    try {
      final uri = Uri.parse(report.downloadUrl);
      final bytes = await ref
          .read(apiClientProvider)
          .getBytes(uri.path, query: uri.hasQuery ? uri.queryParameters : null);
      final directory = await getTemporaryDirectory();
      final file = File('${directory.path}/$filename');
      await file.writeAsBytes(bytes, flush: true);
      if (!mounted) return;
      await SharePlus.instance.share(
        ShareParams(
          files: <XFile>[XFile(file.path, name: filename, mimeType: _mimeFor(report.format))],
          subject: _titleOf(report),
          sharePositionOrigin: _shareOrigin(),
        ),
      );
    } on ApiException catch (error) {
      if (mounted) showAppMessage(context, error.message, isError: true);
    } on Object {
      if (mounted) showAppMessage(context, _downloadFailure, isError: true);
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final report = widget.report;
    return CashEnvelope(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: palette.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(Icons.description_outlined, color: palette.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      upperTr('DOCX rapor'),
                      style: textTheme.labelSmall?.copyWith(color: palette.mutedForeground),
                    ),
                    const SizedBox(height: 4),
                    Text(_titleOf(report), style: textTheme.titleMedium),
                    const SizedBox(height: 2),
                    Text(report.filename, style: textTheme.bodySmall),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: _downloading ? null : _download,
            icon: _downloading
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.download_rounded),
            label: const Text('İndir'),
          ),
        ],
      ),
    );
  }

  Rect? _shareOrigin() {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }
}

String _titleOf(ReportAttachment report) => report.title ?? defaultReportTitle;

String? _mimeFor(String? format) => format == 'docx' ? _docxMime : null;

/// Strips path separators and control characters from the server filename.
String _safeFilename(String name) {
  final cleaned = name.replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1F]'), '_').trim();
  return cleaned.isEmpty || cleaned.startsWith('.') ? _fallbackFilename : cleaned;
}
