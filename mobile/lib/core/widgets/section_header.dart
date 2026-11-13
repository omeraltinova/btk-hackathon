import 'package:flutter/material.dart';

import 'package:cuzdan_kocu/core/format/text_case.dart';
import 'package:cuzdan_kocu/core/theme/app_palette.dart';

/// Section title with an optional uppercase eyebrow (`eyebrow` on the web)
/// and an optional trailing action.
class SectionHeader extends StatelessWidget {
  const SectionHeader({super.key, required this.title, this.eyebrow, this.trailing});

  final String title;
  final String? eyebrow;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: <Widget>[
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              if (eyebrow != null)
                Text(
                  upperTr(eyebrow!),
                  style: textTheme.labelSmall?.copyWith(
                    color: palette.mutedForeground,
                    letterSpacing: 2,
                  ),
                ),
              Text(title, style: textTheme.titleLarge),
            ],
          ),
        ),
        ?trailing,
      ],
    );
  }
}
