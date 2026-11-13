/// Mini markdown renderer for coach messages — Flutter port of the web's
/// `FormattedMessageContent` (frontend/components/ChatMessage.tsx).
///
/// Handled without external packages:
/// - blocks are split on 2+ newlines;
/// - `##`..`####` headings, `---`/`***` dashed dividers, `- `/`* ` bullets,
///   ordered `1. ` lists; plain lines continue the last list item;
/// - inline `**bold**` and `*italic*` spans;
/// - markdown images and image-only lines are removed;
/// - `[label](/api/reports/..)` links render the label text only.
library;

import 'package:flutter/material.dart';

import '../../shared/widgets.dart';

class FormattedMessageContent extends StatelessWidget {
  final String content;

  const FormattedMessageContent({super.key, required this.content});

  static final RegExp _inlinePattern = RegExp(
    r'!\[[^\]]*\]\([^)]+\)' // markdown image — dropped
    r'|\[([^\]]+)\]\(/api/reports/[^)]+\)' // report link — label only
    r'|\*\*([^*]+?)\*\*' // bold
    r'|\*([^*]+?)\*', // italic
  );

  static final RegExp _headingPattern = RegExp(r'^\s*#{2,4}\s+(.+)$');
  static final RegExp _bulletPattern = RegExp(r'^\s*[-*]\s+(.*)$');
  static final RegExp _orderedPattern = RegExp(r'^\s*\d+\.\s+(.*)$');
  static final RegExp _dividerPattern = RegExp(r'^\s*(?:-{3,}|\*{3,})\s*$');
  static final RegExp _imageLinePattern = RegExp(r'^\s*!\[[^\]]*\]\([^)]+\)\s*$');

  @override
  Widget build(BuildContext context) {
    final blocks = content
        .split(RegExp(r'\n{2,}'))
        .map((block) => block.trim())
        .where((block) => block.isNotEmpty)
        .toList();

    final children = <Widget>[];
    for (var i = 0; i < blocks.length; i++) {
      if (i > 0) children.add(const SizedBox(height: 14));
      children.addAll(_renderBlock(blocks[i]));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: children,
    );
  }

  /// Renders one block (a run of non-empty lines) into styled elements.
  List<Widget> _renderBlock(String block) {
    final parts = <Widget>[];
    final lines = block
        .split('\n')
        .map((line) => line.trimRight())
        .where(
            (line) => line.trim().isNotEmpty && !_imageLinePattern.hasMatch(line))
        .toList();

    var paragraphLines = <String>[];
    var listItems = <String>[];
    String? listKind; // "ordered" | "unordered"

    void flushParagraph() {
      if (paragraphLines.isEmpty) return;
      parts.add(_paragraph(paragraphLines));
      paragraphLines = [];
    }

    void flushList() {
      if (listItems.isEmpty) return;
      parts.add(_list(listItems, listKind ?? 'unordered'));
      listItems = [];
      listKind = null;
    }

    for (final line in lines) {
      final heading = _headingPattern.firstMatch(line);
      if (heading != null) {
        flushParagraph();
        flushList();
        parts.add(_heading(heading.group(1)!.trim()));
        continue;
      }
      if (_dividerPattern.hasMatch(line)) {
        flushParagraph();
        flushList();
        parts.add(const DashedDivider());
        continue;
      }
      final bullet = _bulletPattern.firstMatch(line);
      if (bullet != null) {
        flushParagraph();
        if (listKind == 'ordered') flushList();
        listKind = 'unordered';
        listItems.add(bullet.group(1)!.trim());
        continue;
      }
      final ordered = _orderedPattern.firstMatch(line);
      if (ordered != null) {
        flushParagraph();
        if (listKind == 'unordered') flushList();
        listKind = 'ordered';
        listItems.add(ordered.group(1)!.trim());
        continue;
      }
      if (listItems.isNotEmpty) {
        // Continuation line joins the last list item (web parity).
        final last = listItems.removeLast();
        listItems.add('$last ${line.trim()}');
        continue;
      }
      paragraphLines.add(line);
    }

    flushParagraph();
    flushList();

    // Join all elements with a fixed gap (web: space-y-4).
    final elements = <Widget>[];
    for (var i = 0; i < parts.length; i++) {
      if (i > 0) elements.add(const SizedBox(height: 10));
      elements.add(parts[i]);
    }
    return elements;
  }

  Widget _heading(String text) {
    return Text.rich(
      TextSpan(children: _inlineSpans(text)),
      style: const TextStyle(
        fontSize: 16.5,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.3,
        height: 1.35,
      ),
    );
  }

  Widget _paragraph(List<String> lines) {
    final children = <InlineSpan>[];
    for (var i = 0; i < lines.length; i++) {
      children.addAll(_inlineSpans(lines[i]));
      if (i < lines.length - 1) {
        children.add(const TextSpan(text: '\n'));
      }
    }
    return Text.rich(TextSpan(children: children));
  }

  Widget _list(List<String> items, String kind) {
    final ordered = kind == 'ordered';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < items.length; i++)
          Padding(
            padding: EdgeInsets.only(bottom: i == items.length - 1 ? 0 : 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: ordered ? 22 : 13,
                  child: Text(
                    ordered ? '${i + 1}.' : '•',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      height: 1.55,
                    ),
                  ),
                ),
                const SizedBox(width: 3),
                Expanded(
                  child: Text.rich(TextSpan(children: _inlineSpans(items[i]))),
                ),
              ],
            ),
          ),
      ],
    );
  }

  /// Tokenizer for inline markdown; returns styled spans that inherit the
  /// ambient text style for anything they do not override.
  List<InlineSpan> _inlineSpans(String text) {
    final spans = <InlineSpan>[];
    var lastIndex = 0;
    for (final match in _inlinePattern.allMatches(text)) {
      if (match.start > lastIndex) {
        spans.add(TextSpan(text: text.substring(lastIndex, match.start)));
      }
      final whole = match[0]!;
      if (whole.startsWith('![')) {
        // Markdown image — removed entirely (images arrive as attachments).
      } else if (match[1] != null) {
        // Report link — only the label text is shown.
        spans.add(TextSpan(text: match[1]));
      } else if (match[2] != null) {
        spans.add(TextSpan(
          text: match[2],
          style: const TextStyle(fontWeight: FontWeight.w800),
        ));
      } else if (match[3] != null) {
        spans.add(TextSpan(
          text: match[3],
          style: const TextStyle(
            fontStyle: FontStyle.italic,
            fontWeight: FontWeight.w600,
          ),
        ));
      }
      lastIndex = match.start + whole.length;
    }
    if (lastIndex < text.length) {
      spans.add(TextSpan(text: text.substring(lastIndex)));
    }
    return spans;
  }
}
