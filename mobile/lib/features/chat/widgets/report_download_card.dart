import 'package:cuzdan_kocu/core/network/api_error.dart';
import 'package:cuzdan_kocu/core/theme/app_colors.dart';
import 'package:cuzdan_kocu/core/widgets/app_toast.dart';
import 'package:cuzdan_kocu/models/chat_models.dart';
import 'package:cuzdan_kocu/state/core_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Monthly Coach Report DOCX download card matching web report attachment UX.
class ReportDownloadCard extends ConsumerStatefulWidget {
  const ReportDownloadCard({super.key, required this.attachment});

  final ChatReportAttachment attachment;

  @override
  ConsumerState<ReportDownloadCard> createState() => _ReportDownloadCardState();
}

class _ReportDownloadCardState extends ConsumerState<ReportDownloadCard> {
  bool _isDownloading = false;

  Future<void> _download() async {
    setState(() => _isDownloading = true);
    try {
      final bytes = await ref
          .read(apiClientProvider)
          .getBytes(widget.attachment.downloadUrl);
      await saveAndShareBytes(
        bytes: bytes,
        filename: widget.attachment.filename,
        mimeType: 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
        subject: widget.attachment.title,
      );
      if (!mounted) return;
      showAppToast(context, 'Rapor indirildi.');
    } on ApiError catch (err) {
      if (mounted) showAppToast(context, err.detail, isError: true);
    } catch (_) {
      if (mounted) {
        showAppToast(
          context,
          'Rapor indirilemedi, tekrar dener misin?',
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _isDownloading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: c.envelopeFill,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: c.primary.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: c.primary.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            alignment: Alignment.center,
            child: Icon(LucideIcons.fileText, size: 20, color: c.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  widget.attachment.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 2),
                Text(
                  '${widget.attachment.filename} · ${widget.attachment.format.toUpperCase()}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelSmall
                      ?.copyWith(color: c.mutedForeground),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            ),
            onPressed: _isDownloading ? null : _download,
            icon: _isDownloading
                ? SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: c.primaryForeground,
                    ),
                  )
                : const Icon(LucideIcons.download, size: 14),
            label: Text(_isDownloading ? 'İniyor' : 'İndir'),
          ),
        ],
      ),
    );
  }
}
