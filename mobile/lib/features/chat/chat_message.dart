/// Chat bubble — Flutter port of the web's `ChatMessage` component, plus the
/// UI-side message models (`ChatUiMessage`, `ApprovalData`) and attachment
/// renderers (chart / image / report card).
library;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../core/config.dart';
import '../../core/share_origin.dart';
import '../../data/models.dart';
import '../../shared/widgets.dart';
import 'approval_card.dart';
import 'chat_chart.dart';
import 'markdown_text.dart';

/// Pending/decided tool approval attached to an assistant message.
class ApprovalData {
  final String approvalId;
  final String toolName;
  final String actionLabel;
  final String summary;
  final List<String> details;
  final Map<String, dynamic> input;
  final String status; // pending | approved | rejected

  const ApprovalData({
    required this.approvalId,
    required this.toolName,
    required this.actionLabel,
    required this.summary,
    required this.details,
    required this.input,
    this.status = 'pending',
  });

  ApprovalData copyWith({String? status}) => ApprovalData(
    approvalId: approvalId,
    toolName: toolName,
    actionLabel: actionLabel,
    summary: summary,
    details: details,
    input: input,
    status: status ?? this.status,
  );
}

/// Renderable chat message (stream bubbles + hydrated history rows).
class ChatUiMessage {
  final String id;
  final String role; // user | assistant
  final String content;
  final bool isStreaming;
  final List<ConversationAttachment> attachments;
  final List<ApprovalData> approvals;

  const ChatUiMessage({
    required this.id,
    required this.role,
    required this.content,
    this.isStreaming = false,
    this.attachments = const [],
    this.approvals = const [],
  });

  ChatUiMessage copyWith({
    String? content,
    bool? isStreaming,
    List<ConversationAttachment>? attachments,
    List<ApprovalData>? approvals,
  }) => ChatUiMessage(
    id: id,
    role: role,
    content: content ?? this.content,
    isStreaming: isStreaming ?? this.isStreaming,
    attachments: attachments ?? this.attachments,
    approvals: approvals ?? this.approvals,
  );
}

/// Backend may return relative URLs (e.g. `/api/images/..`); image widgets
/// need absolute ones.
String absoluteAttachmentUrl(String? url) {
  if (url == null || url.isEmpty) return '';
  if (url.startsWith('http://') || url.startsWith('https://')) return url;
  return '$apiBaseUrl$url';
}

class ChatBubble extends StatelessWidget {
  final ChatUiMessage message;

  /// "Sesli oku" — reads the message content aloud.
  final void Function(String text) onReadAloud;

  /// Report download handler (API fetch + save/share), owned by the page.
  final Future<void> Function(ConversationAttachment attachment, Rect origin)
  onDownloadReport;
  final void Function(ApprovalData approval) onApprove;
  final void Function(ApprovalData approval) onReject;

  /// Disables approval decision buttons while a reply is streaming.
  final bool approvalsDisabled;

  const ChatBubble({
    super.key,
    required this.message,
    required this.onReadAloud,
    required this.onDownloadReport,
    required this.onApprove,
    required this.onReject,
    this.approvalsDisabled = false,
  });

  @override
  Widget build(BuildContext context) {
    final isAssistant = message.role == 'assistant';
    return isAssistant ? _buildAssistant(context) : _buildUser(context);
  }

  Widget _buildAssistant(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final empty = message.content.trim().isEmpty;
    final displayContent = empty && message.isStreaming
        ? 'Yanıt hazırlanıyor...'
        : message.content;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: scheme.primary,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(14),
              topRight: Radius.circular(14),
              bottomLeft: Radius.circular(14),
              bottomRight: Radius.circular(7),
            ),
          ),
          child: Icon(
            Icons.smart_toy_rounded,
            size: 19,
            color: scheme.onPrimary,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: LedgerCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Cüzdan Koçu',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: scheme.onSurface,
                        ),
                      ),
                    ),
                    if (!empty)
                      IconButton(
                        tooltip: 'Sesli oku',
                        visualDensity: VisualDensity.compact,
                        iconSize: 19,
                        color: scheme.onSurface.withValues(alpha: 0.55),
                        onPressed: () => onReadAloud(message.content),
                        icon: const Icon(Icons.volume_up_rounded),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                DefaultTextStyle(
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.55,
                    color: scheme.onSurface.withValues(alpha: 0.92),
                  ),
                  child: FormattedMessageContent(content: displayContent),
                ),
                if (message.attachments.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  for (final attachment in message.attachments)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: buildAttachment(
                        context,
                        attachment,
                        onDownloadReport: onDownloadReport,
                      ),
                    ),
                ],
                for (final approval in message.approvals)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: ApprovalCard(
                      approvalId: approval.approvalId,
                      toolName: approval.toolName,
                      actionLabel: approval.actionLabel,
                      summary: approval.summary,
                      details: approval.details,
                      input: approval.input,
                      status: approval.status,
                      disabled: approvalsDisabled,
                      onApprove: () => onApprove(approval),
                      onReject: () => onReject(approval),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildUser(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Align(
      alignment: Alignment.centerRight,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 320),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        decoration: BoxDecoration(
          color: scheme.primary,
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(20),
            topRight: Radius.circular(20),
            bottomLeft: Radius.circular(20),
            bottomRight: Radius.circular(8),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Sen',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: scheme.onPrimary,
              ),
            ),
            const SizedBox(height: 3),
            DefaultTextStyle(
              style: TextStyle(
                fontSize: 14,
                height: 1.5,
                color: scheme.onPrimary,
              ),
              child: FormattedMessageContent(content: message.content),
            ),
          ],
        ),
      ),
    );
  }
}

/// Renders a conversation attachment: chart, image or report card.
Widget buildAttachment(
  BuildContext context,
  ConversationAttachment attachment, {
  required Future<void> Function(ConversationAttachment attachment, Rect origin)
  onDownloadReport,
}) {
  switch (attachment.type) {
    case 'chart':
      if (attachment.chart != null) {
        return ChatChartCard(spec: attachment.chart!);
      }
      return const SizedBox.shrink();
    case 'image':
      return _ImageAttachment(attachment: attachment);
    case 'report':
      return ReportAttachmentCard(
        attachment: attachment,
        onDownload: onDownloadReport,
      );
    default:
      return const SizedBox.shrink();
  }
}

class _ImageAttachment extends StatelessWidget {
  final ConversationAttachment attachment;

  const _ImageAttachment({required this.attachment});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final url = absoluteAttachmentUrl(attachment.imageUrl);
    if (url.isEmpty) return const SizedBox.shrink();

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: scheme.outline.withValues(alpha: 0.7)),
        color: scheme.surface.withValues(alpha: 0.85),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CachedNetworkImage(
            imageUrl: url,
            height: 210,
            width: double.infinity,
            fit: BoxFit.cover,
            placeholder: (_, __) => SizedBox(
              height: 210,
              child: Center(
                child: SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            ),
            errorWidget: (_, __, ___) => SizedBox(
              height: 210,
              child: Icon(
                Icons.broken_image_outlined,
                size: 30,
                color: scheme.onSurface.withValues(alpha: 0.4),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            child: Text(
              attachment.altText ?? 'Finansal kavram görseli',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: scheme.onSurface.withValues(alpha: 0.55),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// DOCX report attachment card with an "İndir" button; the page owns the
/// actual download, the card only tracks busy state (web parity).
class ReportAttachmentCard extends StatefulWidget {
  final ConversationAttachment attachment;
  final Future<void> Function(ConversationAttachment attachment, Rect origin)
  onDownload;

  const ReportAttachmentCard({
    super.key,
    required this.attachment,
    required this.onDownload,
  });

  @override
  State<ReportAttachmentCard> createState() => _ReportAttachmentCardState();
}

class _ReportAttachmentCardState extends State<ReportAttachmentCard> {
  bool _downloading = false;

  Future<void> _handleDownload(Rect origin) async {
    if (_downloading) return;
    setState(() => _downloading = true);
    try {
      await widget.onDownload(widget.attachment, origin);
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.surface.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: scheme.outline.withValues(alpha: 0.7)),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: scheme.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              Icons.description_rounded,
              size: 21,
              color: scheme.primary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Eyebrow('DOCX rapor'),
                const SizedBox(height: 2),
                Text(
                  widget.attachment.title ?? 'Aylık Koç Raporu',
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.2,
                    color: scheme.onSurface,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  widget.attachment.filename ?? 'rapor.docx',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: scheme.onSurface.withValues(alpha: 0.55),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Builder(
            builder: (buttonContext) => FilledButton.icon(
              onPressed: _downloading
                  ? null
                  : () => _handleDownload(shareOrigin(buttonContext)),
              icon: _downloading
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.download_rounded, size: 18),
              label: const Text('İndir'),
            ),
          ),
        ],
      ),
    );
  }
}
