import 'package:cuzdan_kocu/core/theme/app_colors.dart';
import 'package:cuzdan_kocu/features/chat/widgets/approval_receipt_card.dart';
import 'package:cuzdan_kocu/features/chat/widgets/chat_chart_card.dart';
import 'package:cuzdan_kocu/features/chat/widgets/report_download_card.dart';
import 'package:cuzdan_kocu/models/chat_models.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Strips inline Markdown image links (`![alt](url)`) and raw backend report
/// download links (`/api/reports/...`) that are already rendered as rich cards.
String sanitizeCoachMarkdown(String raw) {
  var cleaned = raw.replaceAll(RegExp(r'!\[[^\]]*\]\([^)]+\)'), '');
  cleaned = cleaned.replaceAll(
    RegExp(r'\[[^\]]*\]\((?:https?://[^)\s]+)?/api/reports/[^)\s]+\)'),
    '',
  );
  cleaned = cleaned.replaceAll(
    RegExp(r'(?:https?://\S+)?/api/reports/\S+'),
    '',
  );
  cleaned = cleaned.replaceAll(RegExp(r'\n{3,}'), '\n\n');
  return cleaned.trim();
}

/// Lightweight Turkish-friendly rich text renderer for AI Coach Markdown
/// replies (headings, bullet lists, numbered lists, bold, inline code).
class FormattedMessageContent extends StatelessWidget {
  const FormattedMessageContent({
    super.key,
    required this.content,
    this.textColor,
  });

  final String content;
  final Color? textColor;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final color = textColor ?? c.foreground;
    final sanitized = sanitizeCoachMarkdown(content);
    if (sanitized.isEmpty) return const SizedBox.shrink();

    final lines = sanitized.split('\n');
    final widgets = <Widget>[];
    final baseStyle = Theme.of(context).textTheme.bodyMedium!
        .copyWith(color: color, height: 1.5);

    for (final rawLine in lines) {
      final line = rawLine.trimRight();
      if (line.trim().isEmpty) {
        widgets.add(const SizedBox(height: 6));
        continue;
      }

      if (line.startsWith('### ')) {
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(top: 6, bottom: 2),
            child: Text(
              line.substring(4).trim(),
              style: Theme.of(context).textTheme.titleSmall
                  ?.copyWith(color: color, fontWeight: FontWeight.w800),
            ),
          ),
        );
        continue;
      }
      if (line.startsWith('## ') || line.startsWith('# ')) {
        final heading = line.replaceFirst(RegExp(r'^#+\s+'), '').trim();
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(top: 6, bottom: 2),
            child: Text(
              heading,
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(color: color, fontWeight: FontWeight.w900),
            ),
          ),
        );
        continue;
      }

      final bulletMatch = RegExp(r'^[-*•]\s+(.*)$').firstMatch(line.trimLeft());
      if (bulletMatch != null) {
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 3),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  '• ',
                  style: baseStyle.copyWith(fontWeight: FontWeight.w900),
                ),
                Expanded(
                  child: Text.rich(
                    _parseInlineSpans(bulletMatch.group(1)!, baseStyle, c),
                  ),
                ),
              ],
            ),
          ),
        );
        continue;
      }

      widgets.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 3),
          child: Text.rich(_parseInlineSpans(line, baseStyle, c)),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: widgets,
    );
  }

  TextSpan _parseInlineSpans(String line, TextStyle base, CuzdanColors c) {
    final spans = <InlineSpan>[];
    final tokenRegex = RegExp(r'(\*\*[^*]+\*\*|`[^`]+`)');
    var start = 0;

    for (final match in tokenRegex.allMatches(line)) {
      if (match.start > start) {
        spans.add(
          TextSpan(text: line.substring(start, match.start), style: base),
        );
      }
      final token = match.group(0)!;
      if (token.startsWith('**') && token.endsWith('**')) {
        spans.add(
          TextSpan(
            text: token.substring(2, token.length - 2),
            style: base.copyWith(fontWeight: FontWeight.w800),
          ),
        );
      } else if (token.startsWith('`') && token.endsWith('`')) {
        spans.add(
          TextSpan(
            text: token.substring(1, token.length - 1),
            style: base.copyWith(
              fontFamily: 'monospace',
              fontSize: (base.fontSize ?? 14) - 1,
              backgroundColor: c.muted.withValues(alpha: 0.65),
            ),
          ),
        );
      }
      start = match.end;
    }

    if (start < line.length) {
      spans.add(TextSpan(text: line.substring(start), style: base));
    }

    return TextSpan(children: spans);
  }
}

/// Chat message bubble supporting user & assistant roles, streaming indicator,
/// TTS listen toggle, inline charts/images/DOCX reports, and HITL approvals.
class ChatMessageBubble extends StatelessWidget {
  const ChatMessageBubble({
    super.key,
    required this.message,
    required this.isSpeaking,
    required this.approvalDisabled,
    required this.onSpeak,
    this.onApprove,
    this.onReject,
  });

  final ChatMessageItem message;
  final bool isSpeaking;
  final bool approvalDisabled;
  final VoidCallback onSpeak;
  final VoidCallback? onApprove;
  final VoidCallback? onReject;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isUser = message.role == 'user';
    final cleanedContent = sanitizeCoachMarkdown(message.content);

    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.88,
        ),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: isUser ? c.primary : c.card,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(20),
              topRight: const Radius.circular(20),
              bottomLeft: Radius.circular(isUser ? 20 : 6),
              bottomRight: Radius.circular(isUser ? 6 : 20),
            ),
            border: isUser ? null : Border.all(color: c.border),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: c.foreground.withValues(alpha: 0.05),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              if (!isUser)
                Row(
                  children: <Widget>[
                    Icon(LucideIcons.sparkles, size: 14, color: c.primary),
                    const SizedBox(width: 6),
                    Text(
                      'Cüzdan Koçu',
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: c.primary,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const Spacer(),
                    if (!message.isStreaming && cleanedContent.isNotEmpty)
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                        ),
                        onPressed: onSpeak,
                        icon: Icon(
                          isSpeaking
                              ? LucideIcons.volumeX
                              : LucideIcons.volume2,
                          size: 14,
                        ),
                        label: Text(isSpeaking ? 'Durdur' : 'Dinle'),
                      ),
                  ],
                ),
              if (cleanedContent.isNotEmpty) ...<Widget>[
                if (!isUser) const SizedBox(height: 4),
                FormattedMessageContent(
                  content: cleanedContent,
                  textColor: isUser ? c.primaryForeground : c.foreground,
                ),
              ] else if (message.isStreaming) ...<Widget>[
                const SizedBox(height: 6),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: c.primary,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Koç düşünüyor...',
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(color: c.mutedForeground),
                    ),
                  ],
                ),
              ],
              if (message.isStreaming && cleanedContent.isNotEmpty) ...<Widget>[
                const SizedBox(height: 6),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    SizedBox(
                      width: 10,
                      height: 10,
                      child: CircularProgressIndicator(
                        strokeWidth: 1.8,
                        color: c.primary,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Yazıyor...',
                      style: Theme.of(context).textTheme.labelSmall
                          ?.copyWith(color: c.mutedForeground),
                    ),
                  ],
                ),
              ],
              for (final att in message.attachments) ...<Widget>[
                const SizedBox(height: 10),
                switch (att) {
                  ChatChartAttachment() => ChatChartCard(spec: att.spec),
                  ChatImageAttachment() => ChatImageCard(attachment: att),
                  ChatReportAttachment() => ReportDownloadCard(attachment: att),
                },
              ],
              if (message.approval != null) ...<Widget>[
                const SizedBox(height: 10),
                ApprovalReceiptCard(
                  approval: message.approval!,
                  disabled: approvalDisabled,
                  onApprove: onApprove,
                  onReject: onReject,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
