import 'package:flutter/material.dart';

import '../core/theme/app_palette.dart';

/// Lightweight, safe Markdown renderer for coach replies.
///
/// Supports headings, bold/italic, inline code, bullets, ordered lists and
/// dividers. Raw HTML and Markdown images are never rendered as HTML; report
/// links are flattened to plain text because downloads go through the
/// authenticated report card (web `ChatMessage` parity).
class ChatMarkdown extends StatelessWidget {
  const ChatMarkdown(this.text, {super.key, this.color, this.compact = false});

  final String text;
  final Color? color;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final foreground = color ?? palette.foreground;
    final lines = text.split('\n');
    final widgets = <Widget>[];
    for (var rawLine in lines) {
      var line = rawLine.trimRight();
      if (line.trim().isEmpty) {
        widgets.add(SizedBox(height: compact ? 4 : 7));
        continue;
      }
      if (line.trim() == '---' || line.trim() == '***') {
        widgets.add(
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Container(height: 1, color: palette.border),
          ),
        );
        continue;
      }
      // Strip Markdown images and flatten links.
      line = line.replaceAll(RegExp(r'!\[[^\]]*\]\([^)]*\)'), '');
      line = line.replaceAllMapped(
        RegExp(r'\[([^\]]+)\]\(([^)]+)\)'),
        (match) => match.group(1) ?? '',
      );
      var style = Theme.of(context).textTheme.bodyMedium
          ?.copyWith(color: foreground, height: 1.45);
      var prefix = '';
      final heading = RegExp(r'^(#{1,4})\s+(.*)$').firstMatch(line);
      if (heading != null) {
        final level = heading.group(1)!.length;
        line = heading.group(2)!;
        style = Theme.of(context).textTheme.titleLarge?.copyWith(
          color: foreground,
          fontSize: level == 1
              ? 18
              : level == 2
              ? 16.5
              : 15,
        );
      } else if (RegExp(r'^[-*]\s+').hasMatch(line)) {
        prefix = '•  ';
        line = line.replaceFirst(RegExp(r'^[-*]\s+'), '');
      } else if (RegExp(r'^\d+[.)]\s+').hasMatch(line)) {
        final match = RegExp(r'^(\d+[.)])\s+(.*)$').firstMatch(line);
        if (match != null) {
          prefix = '${match.group(1)} ';
          line = match.group(2)!;
        }
      }
      widgets.add(
        Padding(
          padding: EdgeInsets.only(bottom: compact ? 2 : 4),
          child: Text.rich(
            TextSpan(
              children: [
                if (prefix.isNotEmpty) TextSpan(text: prefix, style: style),
                ..._inlineSpans(line, style ?? const TextStyle(), palette),
              ],
            ),
            style: style,
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: widgets,
    );
  }

  List<TextSpan> _inlineSpans(String text, TextStyle base, AppPalette palette) {
    final spans = <TextSpan>[];
    final pattern = RegExp(r'(\*\*[^*]+\*\*|\*[^*]+\*|`[^`]+`)');
    var cursor = 0;
    for (final match in pattern.allMatches(text)) {
      if (match.start > cursor) {
        spans.add(TextSpan(text: text.substring(cursor, match.start)));
      }
      final token = match.group(0)!;
      if (token.startsWith('**')) {
        spans.add(
          TextSpan(
            text: token.substring(2, token.length - 2),
            style: base.copyWith(fontWeight: FontWeight.w700),
          ),
        );
      } else if (token.startsWith('`')) {
        spans.add(
          TextSpan(
            text: token.substring(1, token.length - 1),
            style: base.copyWith(
              fontFamily: 'monospace',
              backgroundColor: palette.muted,
              fontSize: (base.fontSize ?? 14) - 1,
            ),
          ),
        );
      } else {
        spans.add(
          TextSpan(
            text: token.substring(1, token.length - 1),
            style: base.copyWith(fontStyle: FontStyle.italic),
          ),
        );
      }
      cursor = match.end;
    }
    if (cursor < text.length) {
      spans.add(TextSpan(text: text.substring(cursor)));
    }
    return spans;
  }
}
