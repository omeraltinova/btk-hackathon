// Lightweight Turkish-friendly Markdown renderer mirroring `ChatMessage.tsx`:
// - Renders headings (`#`..`####`), bullet & numbered lists, dividers,
//   inline `**bold**`, `*italic*`, `` `code` ``.
// - Strips standalone `![alt](url)` lines (rendered as `ImageChatAttachment`).
// - Converts `[label](/api/reports/...)` links to plain bold text so private
//   reports are downloaded via authenticated `ReportChatAttachment` buttons.

import 'package:flutter/material.dart';

import '../core/theme.dart';

class FormattedMarkdownContent extends StatelessWidget {
  const FormattedMarkdownContent({
    super.key,
    required this.content,
    this.textColor,
  });

  final String content;
  final Color? textColor;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ledger;
    final fg = textColor ?? tokens.foreground;
    final lines = content.replaceAll('\r\n', '\n').split('\n');
    final blocks = <Widget>[];

    for (final rawLine in lines) {
      final trimmed = rawLine.trim();
      if (trimmed.isEmpty) {
        if (blocks.isNotEmpty) {
          blocks.add(const SizedBox(height: 6));
        }
        continue;
      }

      // Skip standalone Markdown image lines (shown via ImageChatAttachment).
      if (RegExp(r'^!\[[^\]]*\]\([^)]+\)$').hasMatch(trimmed)) {
        continue;
      }

      // Horizontal rule.
      if (RegExp(r'^(-{3,}|\*{3,}|_{3,})$').hasMatch(trimmed)) {
        blocks.add(
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Divider(color: tokens.border),
          ),
        );
        continue;
      }

      // Headings.
      final headingMatch = RegExp(r'^(#{1,4})\s+(.+)$').firstMatch(trimmed);
      if (headingMatch != null) {
        final level = headingMatch.group(1)!.length;
        final headingText = _sanitizeLinks(headingMatch.group(2)!);
        final fontSize = switch (level) {
          1 => 19.0,
          2 => 17.5,
          3 => 16.0,
          _ => 15.0,
        };
        blocks.add(
          Padding(
            padding: const EdgeInsets.only(top: 6, bottom: 3),
            child: Text(
              headingText.replaceAll('**', ''),
              style: context.displayStyle(
                fontSize: fontSize,
                fontWeight: FontWeight.w800,
                color: fg,
              ),
            ),
          ),
        );
        continue;
      }

      // Unordered list item.
      final bulletMatch = RegExp(r'^(?:[-*•])\s+(.+)$').firstMatch(trimmed);
      if (bulletMatch != null) {
        blocks.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.only(top: 6, right: 8),
                  child: Container(
                    width: 5.5,
                    height: 5.5,
                    decoration: BoxDecoration(
                      color: tokens.primary,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
                Expanded(
                  child: Text.rich(
                    _buildInlineSpans(bulletMatch.group(1)!, fg, tokens),
                    style: TextStyle(fontSize: 14, height: 1.48, color: fg),
                  ),
                ),
              ],
            ),
          ),
        );
        continue;
      }

      // Ordered list item.
      final numberedMatch = RegExp(r'^(\d+)\.\s+(.+)$').firstMatch(trimmed);
      if (numberedMatch != null) {
        blocks.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                SizedBox(
                  width: 22,
                  child: Text(
                    '${numberedMatch.group(1)}.',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: tokens.primary,
                      height: 1.48,
                    ),
                  ),
                ),
                Expanded(
                  child: Text.rich(
                    _buildInlineSpans(numberedMatch.group(2)!, fg, tokens),
                    style: TextStyle(fontSize: 14, height: 1.48, color: fg),
                  ),
                ),
              ],
            ),
          ),
        );
        continue;
      }

      // Standard paragraph line.
      blocks.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 3),
          child: Text.rich(
            _buildInlineSpans(trimmed, fg, tokens),
            style: TextStyle(fontSize: 14, height: 1.5, color: fg),
          ),
        ),
      );
    }

    if (blocks.isEmpty) {
      return Text(
        content,
        style: TextStyle(fontSize: 14, height: 1.5, color: fg),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: blocks,
    );
  }

  String _sanitizeLinks(String raw) {
    // Strip inline images and convert markdown links `[label](url)` to `**label**`.
    return raw
        .replaceAll(RegExp(r'!\[[^\]]*\]\([^)]+\)'), '')
        .replaceAllMapped(
          RegExp(r'\[([^\]]+)\]\(([^)]+)\)'),
          (Match m) => '**${m.group(1) ?? ''}**',
        );
  }

  TextSpan _buildInlineSpans(
    String rawText,
    Color baseColor,
    LedgerTokens tokens,
  ) {
    final cleaned = _sanitizeLinks(rawText);
    final spans = <InlineSpan>[];
    final pattern = RegExp(r'(\*\*[^*]+\*\*|`[^`]+`|\*[^*]+\*)');
    var cursor = 0;

    for (final match in pattern.allMatches(cleaned)) {
      if (match.start > cursor) {
        spans.add(TextSpan(text: cleaned.substring(cursor, match.start)));
      }
      final token = match.group(0)!;
      if (token.startsWith('**') && token.endsWith('**') && token.length > 4) {
        spans.add(
          TextSpan(
            text: token.substring(2, token.length - 2),
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
        );
      } else if (token.startsWith('`') &&
          token.endsWith('`') &&
          token.length > 2) {
        spans.add(
          TextSpan(
            text: token.substring(1, token.length - 1),
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 12.5,
              backgroundColor: tokens.muted,
              fontWeight: FontWeight.w600,
            ),
          ),
        );
      } else if (token.startsWith('*') &&
          token.endsWith('*') &&
          token.length > 2) {
        spans.add(
          TextSpan(
            text: token.substring(1, token.length - 1),
            style: const TextStyle(fontStyle: FontStyle.italic),
          ),
        );
      } else {
        spans.add(TextSpan(text: token));
      }
      cursor = match.end;
    }

    if (cursor < cleaned.length) {
      spans.add(TextSpan(text: cleaned.substring(cursor)));
    }

    return TextSpan(
      style: TextStyle(color: baseColor),
      children: spans,
    );
  }
}
