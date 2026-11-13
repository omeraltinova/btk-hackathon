import 'package:flutter/material.dart';

import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/core/widgets/receipt_tape.dart';
import 'package:cuzdan_kocu/core/widgets/stamp_label.dart';
import 'package:cuzdan_kocu/features/learn/application/learn_catalog.dart';
import 'package:cuzdan_kocu/core/format/text_case.dart';

/// Intro panel with the started-lessons progress. Progress counts starts, not completions.
class LearnHeader extends StatelessWidget {
  const LearnHeader({super.key, required this.startedCount, required this.nextLesson});

  final int startedCount;
  final LearnLesson? nextLesson;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final total = learnLessons.length;
    final percent = (startedCount / total * 100).round();
    final mutedBody = textTheme.bodyMedium?.copyWith(color: palette.mutedForeground);
    final next = nextLesson;

    return ReceiptTape(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          StampLabel(upperTr('Finans Okulu')),
          const SizedBox(height: 12),
          Text('Seviyene göre ders seç, sohbette başlat', style: textTheme.headlineMedium),
          const SizedBox(height: 8),
          Text(
            'Dersler kontrollü başlıklardan başlar; koç cevabı sohbet ekranında üretir. Fon, hisse, kripto, altın veya döviz başlıklarında belirli ürün seçimi ve getiri iddiası yoktur.',
            style: mutedBody,
          ),
          const SizedBox(height: 16),
          DecoratedBox(
            decoration: BoxDecoration(
              color: palette.primary.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(palette.radiusLarge),
              border: Border.all(color: palette.primary.withValues(alpha: 0.3)),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    upperTr('Başlanan dersler'),
                    style: textTheme.labelSmall?.copyWith(
                      color: palette.mutedForeground,
                      letterSpacing: 1.8,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text('%$percent', style: textTheme.displaySmall),
                  const SizedBox(height: 12),
                  LinearProgressIndicator(
                    value: startedCount / total,
                    minHeight: 12,
                    borderRadius: BorderRadius.circular(999),
                    backgroundColor: palette.background.withValues(alpha: 0.8),
                  ),
                  const SizedBox(height: 12),
                  Text('$startedCount/$total ders başlatıldı.', style: mutedBody),
                  const SizedBox(height: 4),
                  Text.rich(
                    TextSpan(
                      style: mutedBody,
                      children: next == null
                          ? <InlineSpan>[const TextSpan(text: 'Tüm dersler başlatıldı.')]
                          : <InlineSpan>[
                              const TextSpan(text: 'Sıradaki ders: '),
                              TextSpan(
                                text: next.title,
                                style: textTheme.titleSmall?.copyWith(color: palette.foreground),
                              ),
                            ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
