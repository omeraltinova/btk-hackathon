import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:cuzdan_kocu/core/format/date_format.dart';
import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/core/widgets/receipt_tape.dart';
import 'package:cuzdan_kocu/core/widgets/stamp_label.dart';
import 'package:cuzdan_kocu/features/learn/application/weekly_quiz.dart';
import 'package:cuzdan_kocu/core/format/text_case.dart';

/// Weekly mini quiz on Finans Okulu. One answer per ISO week, kept on this device.
/// Educational only: it never recommends a product, fund or trade.
class WeeklyQuizCard extends ConsumerWidget {
  const WeeklyQuizCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final isoWeek = isoWeekOf(istanbulNow());
    final weekId = isoWeekId(isoWeek);
    final question = weeklyQuizQuestionFor(isoWeek);
    final stored = ref.watch(weeklyQuizAnswerProvider);
    final answers = ref.read(weeklyQuizAnswerProvider.notifier);
    final selectedIndex = stored?.weekId == weekId ? stored?.answeredIndex : null;
    final isAnswered = selectedIndex != null;
    final isCorrect = selectedIndex == question.correctIndex;

    final optionTiles = <Widget>[
      for (var index = 0; index < question.options.length; index++)
        Padding(
          padding: EdgeInsets.only(top: index == 0 ? 0 : 8),
          child: _OptionTile(
            label: question.options[index],
            selected: selectedIndex == index,
            tone: _toneFor(
              isAnswered: isAnswered,
              selected: selectedIndex == index,
              isCorrectOption: index == question.correctIndex,
            ),
            onTap: isAnswered
                ? null
                : () => answers.answer(
                    weekId: weekId,
                    index: index,
                    correctIndex: question.correctIndex,
                  ),
          ),
        ),
    ];

    return ReceiptTape(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              StampLabel(upperTr('Bu hafta sorusu')),
              const Spacer(),
              Text(weekId, style: textTheme.labelMedium?.copyWith(color: palette.mutedForeground)),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Icon(Icons.help_outline, size: 20, color: palette.primary),
              ),
              const SizedBox(width: 8),
              Expanded(child: Text(question.prompt, style: textTheme.headlineSmall)),
            ],
          ),
          const SizedBox(height: 16),
          ...optionTiles,
          const SizedBox(height: 16),
          if (isAnswered)
            _FeedbackBox(isCorrect: isCorrect, explanation: question.explanation)
          else
            Text('Bir şıkka dokun; cevap haftalık olarak yenilenir.', style: textTheme.bodySmall),
        ],
      ),
    );
  }
}

enum _OptionTone { open, correct, wrong, dimmed }

_OptionTone _toneFor({
  required bool isAnswered,
  required bool selected,
  required bool isCorrectOption,
}) {
  if (!isAnswered) return _OptionTone.open;
  if (isCorrectOption) return _OptionTone.correct;
  if (selected) return _OptionTone.wrong;
  return _OptionTone.dimmed;
}

class _OptionTile extends StatelessWidget {
  const _OptionTile({
    required this.label,
    required this.selected,
    required this.tone,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final _OptionTone tone;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final (fill, border, textColor) = switch (tone) {
      _OptionTone.open => (
        palette.background.withValues(alpha: 0.7),
        palette.border.withValues(alpha: 0.7),
        palette.foreground,
      ),
      _OptionTone.correct => (
        palette.primary.withValues(alpha: 0.15),
        palette.primary,
        palette.foreground,
      ),
      _OptionTone.wrong => (
        palette.destructive.withValues(alpha: 0.1),
        palette.destructive,
        palette.foreground,
      ),
      _OptionTone.dimmed => (
        palette.background.withValues(alpha: 0.55),
        palette.border.withValues(alpha: 0.6),
        palette.mutedForeground,
      ),
    };
    final Widget? trailing = switch (tone) {
      _OptionTone.correct => Icon(Icons.check, size: 18, color: palette.primary),
      _OptionTone.wrong => Icon(Icons.close, size: 18, color: palette.destructive),
      _OptionTone.open || _OptionTone.dimmed => null,
    };
    final radius = BorderRadius.circular(16);

    return Semantics(
      button: true,
      selected: selected,
      enabled: onTap != null,
      child: Material(
        color: Colors.transparent,
        borderRadius: radius,
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: Ink(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: fill,
              borderRadius: radius,
              border: Border.all(color: border),
            ),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(label, style: textTheme.titleSmall?.copyWith(color: textColor)),
                ),
                if (trailing != null) ...<Widget>[const SizedBox(width: 12), trailing],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FeedbackBox extends StatelessWidget {
  const _FeedbackBox({required this.isCorrect, required this.explanation});

  final bool isCorrect;
  final String explanation;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final tint = isCorrect ? palette.primary : palette.destructive;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: tint.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: tint.withValues(alpha: isCorrect ? 0.4 : 0.35)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              isCorrect ? 'Doğru cevap.' : 'Bir sonraki haftaya not.',
              style: textTheme.titleSmall,
            ),
            const SizedBox(height: 4),
            Text(
              explanation,
              style: textTheme.bodyMedium?.copyWith(color: palette.mutedForeground),
            ),
            const SizedBox(height: 8),
            Text(
              'Sonraki soru pazartesi yenilenir; bu hafta için yanıt kaydedildi.',
              style: textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
