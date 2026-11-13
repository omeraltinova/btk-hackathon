import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import 'common.dart';

/// Minimal markdown renderer for chat replies.
///
/// The agent's replies use a small markdown subset (headers, bold, italics,
/// bullet/numbered lists, inline code). Instead of pulling a heavy package we
/// render exactly that subset with full control over ledger styling.
class SimpleMarkdown extends StatelessWidget {
  const SimpleMarkdown({
    super.key,
    required this.data,
    this.baseFontSize = 13.5,
    this.onLinkTap,
  });

  final String data;
  final double baseFontSize;

  /// Called for markdown links (e.g. `/api/reports/{id}/download`).
  final void Function(String href)? onLinkTap;

  @override
  Widget build(BuildContext context) {
    final LedgerPalette p = context.palette;
    final List<Widget> blocks = <Widget>[];

    for (final String rawLine in data.split('\n')) {
      final String line = rawLine.trimRight();
      if (line.trim().isEmpty) {
        blocks.add(const SizedBox(height: 6));
        continue;
      }
      // Headers
      final RegExpMatch? header = RegExp(r'^(#{1,3})\s+(.*)$').firstMatch(line.trim());
      if (header != null) {
        final int level = header.group(1)!.length;
        blocks.add(Padding(
          padding: const EdgeInsets.only(top: 4, bottom: 4),
          child: Text(
            header.group(2)!.trim(),
            style: TextStyle(
              fontSize: baseFontSize + (4 - level),
              fontWeight: FontWeight.w800,
              color: p.foreground,
              height: 1.3,
            ),
          ),
        ));
        continue;
      }
      // Bullet list
      final RegExpMatch? bullet = RegExp(r'^\s*[-*•]\s+(.*)$').firstMatch(line);
      if (bullet != null) {
        blocks.add(Padding(
          padding: const EdgeInsets.only(left: 12, bottom: 3),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 7),
                child: Container(
                  width: 4,
                  height: 4,
                  decoration: BoxDecoration(color: p.primary, shape: BoxShape.circle),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _inline(bullet.group(1)!.trim(), p),
              ),
            ],
          ),
        ));
        continue;
      }
      // Numbered list
      final RegExpMatch? numbered = RegExp(r'^\s*(\d+\.)\s+(.*)$').firstMatch(line);
      if (numbered != null) {
        blocks.add(Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 3),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${numbered.group(1)} ',
                style: TextStyle(
                  fontSize: baseFontSize,
                  fontWeight: FontWeight.w800,
                  color: p.primary,
                ),
              ),
              Expanded(child: _inline(numbered.group(2)!.trim(), p)),
            ],
          ),
        ));
        continue;
      }
      // Paragraph
      blocks.add(Padding(
        padding: const EdgeInsets.only(bottom: 3),
        child: _inline(line, p),
      ));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: blocks,
    );
  }

  /// Inline rendering with **bold**, *italic*, `code` and link support.
  /// Report links (`/api/reports/...`) render as tappable download chips via
  /// [onLinkTap]; other links render as underlined text.
  Widget _inline(String text, LedgerPalette p) {
    final List<InlineSpan> spans = <InlineSpan>[];
    final RegExp pattern = RegExp(r'\*\*(.+?)\*\*|\*(.+?)\*|`(.+?)`|\[([^\]]+)\]\(([^)]+)\)');
    int cursor = 0;
    for (final RegExpMatch match in pattern.allMatches(text)) {
      if (match.start > cursor) {
        spans.add(_plain(text.substring(cursor, match.start), p));
      }
      if (match.group(1) != null) {
        spans.add(TextSpan(
          text: match.group(1),
          style: TextStyle(
            fontSize: baseFontSize,
            fontWeight: FontWeight.w800,
            color: p.foreground,
          ),
        ));
      } else if (match.group(2) != null) {
        spans.add(TextSpan(
          text: match.group(2),
          style: TextStyle(
            fontSize: baseFontSize,
            fontStyle: FontStyle.italic,
            color: p.foreground,
          ),
        ));
      } else if (match.group(3) != null) {
        spans.add(TextSpan(
          text: match.group(3),
          style: TextStyle(
            fontSize: baseFontSize - 1.5,
            fontFamily: 'monospace',
            color: p.primary,
          ),
        ));
      } else if (match.group(4) != null && match.group(5) != null) {
        final String label = match.group(4)!;
        final String href = match.group(5)!;
        spans.add(
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: onLinkTap == null ? null : () => onLinkTap!(href),
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 2),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: p.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: p.primary.withValues(alpha: 0.4)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      href.contains('/api/reports') ? Icons.description_outlined : Icons.link,
                      size: 13,
                      color: p.primary,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: baseFontSize - 1,
                        fontWeight: FontWeight.w700,
                        color: p.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }
      cursor = match.end;
    }
    if (cursor < text.length) {
      spans.add(_plain(text.substring(cursor), p));
    }
    return SelectableText.rich(
      TextSpan(
        style: TextStyle(fontSize: baseFontSize, color: p.foreground, height: 1.45),
        children: spans,
      ),
    );
  }

  TextSpan _plain(String text, LedgerPalette p) => TextSpan(
        text: text,
        style: TextStyle(fontSize: baseFontSize, color: p.foreground, height: 1.45),
      );
}
