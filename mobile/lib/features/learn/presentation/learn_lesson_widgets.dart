import 'package:flutter/material.dart';

import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/core/widgets/ledger_sheet.dart';
import 'package:cuzdan_kocu/features/learn/application/learn_catalog.dart';
import 'package:cuzdan_kocu/core/format/text_case.dart';

/// Level tabs. The selected level is filled with the ink green, as on the web.
class LearnLevelChips extends StatelessWidget {
  const LearnLevelChips({super.key, required this.selected, required this.onSelected});

  final LearnLevel selected;
  final ValueChanged<LearnLevel> onSelected;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: <Widget>[
        for (final level in LearnLevel.values)
          ChoiceChip(
            label: Text(level.label),
            selected: level == selected,
            onSelected: (_) => onSelected(level),
            showCheckmark: false,
            selectedColor: palette.primary,
            backgroundColor: palette.card,
            side: BorderSide(color: level == selected ? palette.primary : palette.border),
            labelStyle: textTheme.labelLarge?.copyWith(
              color: level == selected ? palette.primaryForeground : palette.foreground,
            ),
          ),
      ],
    );
  }
}

/// One predefined lesson. Both buttons only queue the prompt for the chat tab.
class LearnLessonCard extends StatelessWidget {
  const LearnLessonCard({
    super.key,
    required this.lesson,
    required this.started,
    required this.onStart,
    required this.onStartVisual,
  });

  final LearnLesson lesson;
  final bool started;
  final VoidCallback onStart;
  final VoidCallback onStartVisual;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    return LedgerSheet(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      upperTr(lesson.tag),
                      style: textTheme.labelSmall?.copyWith(
                        color: palette.mutedForeground,
                        letterSpacing: 1.8,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(lesson.title, style: textTheme.titleLarge),
                    if (lesson.sensitive) ...<Widget>[
                      const SizedBox(height: 6),
                      Text(
                        'Eğitim amaçlıdır; ürün veya getiri önerisi içermez.',
                        style: textTheme.bodySmall,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Icon(started ? Icons.check_circle : Icons.menu_book, color: palette.primary),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              FilledButton.icon(
                onPressed: onStart,
                icon: const Icon(Icons.chat_bubble_outline, size: 18),
                label: const Text('Sohbette anlat'),
              ),
              FilledButton.icon(
                onPressed: onStartVisual,
                style: FilledButton.styleFrom(
                  backgroundColor: palette.secondary,
                  foregroundColor: palette.secondaryForeground,
                ),
                icon: const Icon(Icons.add_photo_alternate_outlined, size: 18),
                label: const Text('Görselle anlat'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
