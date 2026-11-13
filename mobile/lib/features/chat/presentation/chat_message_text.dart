import 'package:flutter/material.dart';

import 'package:cuzdan_kocu/core/theme/app_palette.dart';

final RegExp _paragraphBreak = RegExp(r'\n{2,}');
final RegExp _headingLine = RegExp(r'^\s*#{2,4}\s+(.+)$');
final RegExp _dividerLine = RegExp(r'^\s*(?:-{3,}|\*{3,})\s*$');
final RegExp _bulletPrefix = RegExp(r'^\s*[-*]\s+');
final RegExp _orderedPrefix = RegExp(r'^\s*\d+\.\s+');
final RegExp _imageLine = RegExp(r'^\s*!\[[^\]]*\]\([^)]+\)\s*$');
final RegExp _inlinePattern = RegExp(
  r'!\[[^\]]*\]\([^)]+\)|\[([^\]]+)\]\((\/api\/reports\/[^)]+)\)|\*\*([^*]+?)\*\*|\*([^*]+?)\*',
);

/// Renders chat text with the web's safe Markdown subset: bold, italics, headings,
/// bullet and numbered lists and dividers. Image lines are dropped, and report
/// links are shown as plain text. Raw HTML is never interpreted.
///
/// User messages sit on the primary color, so their text and links use
/// `primaryForeground`; assistant text uses `foreground`.
class ChatMessageText extends StatelessWidget {
  const ChatMessageText({super.key, required this.text, required this.isUser});

  final String text;
  final bool isUser;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final ink = isUser ? palette.primaryForeground : palette.foreground;
    final body = (isUser ? textTheme.bodyMedium : textTheme.bodyLarge)?.copyWith(
      color: ink,
      height: isUser ? 1.5 : 1.55,
    );
    final heading = textTheme.titleMedium?.copyWith(color: ink, height: 1.3);
    final rule = isUser ? ink.withValues(alpha: 0.35) : palette.border;
    final blocks = _parseBlocks(text);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (var index = 0; index < blocks.length; index++) ...<Widget>[
          if (index > 0) const SizedBox(height: 12),
          _buildBlock(blocks[index], body ?? const TextStyle(), heading ?? const TextStyle(), rule),
        ],
      ],
    );
  }
}

sealed class _Block {
  const _Block();
}

class _ParagraphBlock extends _Block {
  const _ParagraphBlock(this.lines);

  final List<String> lines;
}

class _HeadingBlock extends _Block {
  const _HeadingBlock(this.text);

  final String text;
}

class _ListBlock extends _Block {
  const _ListBlock({required this.ordered, required this.items});

  final bool ordered;
  final List<String> items;
}

class _DividerBlock extends _Block {
  const _DividerBlock();
}

Widget _buildBlock(_Block block, TextStyle body, TextStyle heading, Color rule) {
  return switch (block) {
    _ParagraphBlock(:final lines) => Text.rich(
      TextSpan(style: body, children: _paragraphSpans(lines, body)),
    ),
    _HeadingBlock(:final text) => Text.rich(
      TextSpan(style: heading, children: _inline(text, heading)),
    ),
    _ListBlock(:final ordered, :final items) => _ListItems(
      ordered: ordered,
      items: items,
      style: body,
    ),
    _DividerBlock() => Divider(height: 24, color: rule),
  };
}

class _ListItems extends StatelessWidget {
  const _ListItems({required this.ordered, required this.items, required this.style});

  final bool ordered;
  final List<String> items;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (var index = 0; index < items.length; index++) ...<Widget>[
          if (index > 0) const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              SizedBox(width: 24, child: Text(ordered ? '${index + 1}.' : '•', style: style)),
              Expanded(
                child: Text.rich(TextSpan(style: style, children: _inline(items[index], style))),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

List<InlineSpan> _paragraphSpans(List<String> lines, TextStyle style) {
  final spans = <InlineSpan>[];
  for (var index = 0; index < lines.length; index++) {
    if (index > 0) spans.add(TextSpan(text: '\n', style: style));
    spans.addAll(_inline(lines[index], style));
  }
  return spans;
}

/// Inline markup in one line. Links keep their text in the caller's color.
List<InlineSpan> _inline(String text, TextStyle style) {
  final spans = <InlineSpan>[];
  var last = 0;
  for (final match in _inlinePattern.allMatches(text)) {
    if (match.start > last) {
      spans.add(TextSpan(text: text.substring(last, match.start), style: style));
    }
    last = match.end;
    final String whole = match.group(0) ?? '';
    if (whole.startsWith('![')) continue;
    final String? link = match.group(1);
    final String? bold = match.group(3);
    final String? italic = match.group(4);
    if (link != null && match.group(2) != null) {
      spans.add(TextSpan(text: link, style: style));
    } else if (bold != null) {
      spans.add(
        TextSpan(
          text: bold,
          style: style.copyWith(fontVariations: const <FontVariation>[FontVariation('wght', 800)]),
        ),
      );
    } else if (italic != null) {
      spans.add(
        TextSpan(
          text: italic,
          style: style.copyWith(
            fontStyle: FontStyle.italic,
            fontVariations: const <FontVariation>[FontVariation('wght', 600)],
          ),
        ),
      );
    }
  }
  if (last < text.length) {
    spans.add(TextSpan(text: text.substring(last), style: style));
  }
  return spans.isEmpty ? <InlineSpan>[TextSpan(text: text, style: style)] : spans;
}

List<_Block> _parseBlocks(String content) {
  final blocks = <_Block>[];
  for (final chunk in content.split(_paragraphBreak)) {
    final block = chunk.trim();
    if (block.isNotEmpty) blocks.addAll(_parseBlock(block));
  }
  return blocks;
}

/// One blank-line block: headings, dividers and lists interrupt paragraphs, and a
/// plain line after a list item continues that item (web `renderBlock`).
List<_Block> _parseBlock(String block) {
  final elements = <_Block>[];
  final paragraph = <String>[];
  final items = <String>[];
  var ordered = false;

  void flushParagraph() {
    if (paragraph.isEmpty) return;
    elements.add(_ParagraphBlock(List<String>.of(paragraph)));
    paragraph.clear();
  }

  void flushList() {
    if (items.isEmpty) return;
    elements.add(_ListBlock(ordered: ordered, items: List<String>.of(items)));
    items.clear();
  }

  final lines = block
      .split('\n')
      .map((line) => line.trimRight())
      .where((line) => line.trim().isNotEmpty && !_imageLine.hasMatch(line));
  for (final line in lines) {
    final heading = _headingLine.firstMatch(line);
    if (heading != null) {
      flushParagraph();
      flushList();
      elements.add(_HeadingBlock(heading.group(1)?.trim() ?? ''));
    } else if (_dividerLine.hasMatch(line)) {
      flushParagraph();
      flushList();
      elements.add(const _DividerBlock());
    } else if (_bulletPrefix.hasMatch(line)) {
      flushParagraph();
      if (ordered) flushList();
      ordered = false;
      items.add(line.replaceFirst(_bulletPrefix, '').trim());
    } else if (_orderedPrefix.hasMatch(line)) {
      flushParagraph();
      if (!ordered) flushList();
      ordered = true;
      items.add(line.replaceFirst(_orderedPrefix, '').trim());
    } else if (items.isNotEmpty) {
      items[items.length - 1] = '${items.last} ${line.trim()}';
    } else {
      paragraph.add(line);
    }
  }
  flushParagraph();
  flushList();
  return elements;
}
