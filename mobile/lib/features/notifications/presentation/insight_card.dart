import 'package:flutter/material.dart';

import 'package:cuzdan_kocu/core/format/date_format.dart';
import 'package:cuzdan_kocu/core/models/misc_models.dart';
import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/features/notifications/presentation/insight_format.dart';

/// One coach note in the notifications sheet. Unread notes get the green tint of the web bell.
class InsightCard extends StatelessWidget {
  const InsightCard({
    super.key,
    required this.insight,
    required this.isUnread,
    required this.onDismiss,
    required this.onOpen,
  });

  final ProactiveInsight insight;
  final bool isUnread;
  final VoidCallback onDismiss;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final severityColor = insightSeverityColor(palette, insight.severity);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: isUnread
            ? palette.primary.withValues(alpha: 0.05)
            : palette.muted.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(palette.radius),
        border: Border.all(
          color: isUnread
              ? palette.primary.withValues(alpha: 0.45)
              : palette.border.withValues(alpha: 0.7),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 8, 4, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Row(
                    children: <Widget>[
                      DecoratedBox(
                        decoration: BoxDecoration(color: severityColor, shape: BoxShape.circle),
                        child: const SizedBox(width: 8, height: 8),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          '${insightSeverityLabel(insight.severity)} · '
                          '${formatDateTime(insight.createdAt)}',
                          style: textTheme.labelMedium?.copyWith(color: palette.mutedForeground),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Bildirimi kapat',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.close, size: 18),
                  onPressed: onDismiss,
                ),
              ],
            ),
            Text(
              insight.title,
              style: textTheme.titleMedium,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 6),
            Text(
              insight.content,
              style: textTheme.bodyMedium?.copyWith(color: palette.mutedForeground),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: onOpen,
                icon: const Icon(Icons.open_in_new, size: 16),
                label: Text(insight.actionLabel ?? 'Detaya bak'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
