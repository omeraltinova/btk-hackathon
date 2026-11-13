import 'package:flutter/material.dart';

import 'package:cuzdan_kocu/core/format/text_case.dart';
import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/features/chat/application/chat_state.dart';

const String _eyebrow = 'Kanıt defteri';
const String _title = 'Araç izi';
const String _emptyCopy =
    'İlk araç çağrısı burada görünecek. Sohbet sekmesi kalabalıklaşmadan yanıtın hangi veriye dayandığını izleyebilirsin.';

/// The tool trace ("Araç izi"), newest first, as an evidence list (web tools panel).
class ChatToolsPanel extends StatelessWidget {
  const ChatToolsPanel({super.key, required this.items, required this.isStreaming});

  final List<ChatTraceItem> items;
  final bool isStreaming;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    upperTr(_eyebrow),
                    style: textTheme.labelSmall?.copyWith(color: palette.mutedForeground),
                  ),
                  const SizedBox(height: 4),
                  Text(_title, style: textTheme.headlineSmall),
                ],
              ),
            ),
            if (isStreaming)
              SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2, color: palette.primary),
              ),
          ],
        ),
        const SizedBox(height: 16),
        if (items.isEmpty)
          Text(_emptyCopy, style: textTheme.bodyMedium?.copyWith(color: palette.mutedForeground))
        else ...<Widget>[
          for (final item in items)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: palette.card,
                  borderRadius: BorderRadius.circular(palette.radius),
                  border: Border.all(color: palette.border.withValues(alpha: 0.6)),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(item.name, style: textTheme.titleSmall),
                      const SizedBox(height: 2),
                      Text(item.detail, style: textTheme.bodySmall),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ],
    );
  }
}
