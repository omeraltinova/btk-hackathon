import 'package:cuzdan_kocu/core/theme/app_colors.dart';
import 'package:cuzdan_kocu/core/utils/iso_week.dart';
import 'package:cuzdan_kocu/core/widgets/ledger_surfaces.dart';
import 'package:cuzdan_kocu/models/learn_models.dart';
import 'package:cuzdan_kocu/state/core_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Weekly rotating financial literacy mini-quiz matching `WeeklyQuizCard.tsx`.
class WeeklyQuizCard extends ConsumerStatefulWidget {
  const WeeklyQuizCard({super.key});

  @override
  ConsumerState<WeeklyQuizCard> createState() => _WeeklyQuizCardState();
}

class _WeeklyQuizCardState extends ConsumerState<WeeklyQuizCard> {
  late String _weekId;
  int? _selectedIndex;

  @override
  void initState() {
    super.initState();
    _weekId = getIsoWeekId(DateTime.now());
    final stored = ref.read(localStoreProvider).readWeeklyQuizAnswer();
    if (stored != null && stored['weekId'] == _weekId) {
      _selectedIndex = (stored['answeredIndex'] as num?)?.toInt();
    }
  }

  Future<void> _selectOption(int index, WeeklyQuestion question) async {
    if (_selectedIndex != null) return;
    setState(() => _selectedIndex = index);
    await ref
        .read(localStoreProvider)
        .writeWeeklyQuizAnswer(
          weekId: _weekId,
          answeredIndex: index,
          correct: index == question.correctIndex,
        );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final question =
        kWeeklyQuestions[weekIndexFromId(_weekId) % kWeeklyQuestions.length];
    final isAnswered = _selectedIndex != null;
    final isCorrect = _selectedIndex == question.correctIndex;

    return ReceiptTapeCard(
      padding: const EdgeInsets.fromLTRB(18, 22, 18, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const StampLabel(
                text: 'Bu hafta sorusu',
                icon: LucideIcons.sparkles,
                rotate: false,
              ),
              const Spacer(),
              Text(
                _weekId,
                style: Theme.of(context).textTheme.labelMedium
                    ?.copyWith(color: c.mutedForeground),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Icon(LucideIcons.circleHelp, size: 20, color: c.primary),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  question.prompt,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          for (var i = 0; i < question.options.length; i++) ...<Widget>[
            _QuizOptionTile(
              label: question.options[i],
              isAnswered: isAnswered,
              isCorrectOption: i == question.correctIndex,
              isSelected: _selectedIndex == i,
              onTap: () => _selectOption(i, question),
            ),
            if (i < question.options.length - 1) const SizedBox(height: 8),
          ],
          const SizedBox(height: 12),
          if (isAnswered)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: (isCorrect ? c.primary : c.destructive).withValues(
                  alpha: 0.11,
                ),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: (isCorrect ? c.primary : c.destructive).withValues(
                    alpha: 0.4,
                  ),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    isCorrect ? 'Doğru cevap.' : 'Bir sonraki haftaya not.',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    question.explanation,
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: c.foreground),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Sonraki soru pazartesi yenilenir; bu hafta için yanıt kaydedildi.',
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(fontSize: 11.5),
                  ),
                ],
              ),
            )
          else
            Text(
              'Bir şıkka dokun; cevap haftalık olarak yenilenir.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
        ],
      ),
    );
  }
}

class _QuizOptionTile extends StatelessWidget {
  const _QuizOptionTile({
    required this.label,
    required this.isAnswered,
    required this.isCorrectOption,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final bool isAnswered;
  final bool isCorrectOption;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final highlightCorrect = isAnswered && isCorrectOption;
    final highlightWrong = isAnswered && isSelected && !isCorrectOption;

    final bg = highlightCorrect
        ? c.primary.withValues(alpha: 0.15)
        : highlightWrong
        ? c.destructive.withValues(alpha: 0.12)
        : c.background.withValues(alpha: 0.78);
    final border = highlightCorrect
        ? c.primary
        : highlightWrong
        ? c.destructive
        : c.border.withValues(alpha: 0.8);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: isAnswered ? null : onTap,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: border),
          ),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  label,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: (isAnswered && !highlightCorrect && !highlightWrong)
                        ? c.mutedForeground
                        : c.foreground,
                  ),
                ),
              ),
              if (highlightCorrect)
                Icon(LucideIcons.check, size: 17, color: c.primary),
              if (highlightWrong)
                Icon(LucideIcons.x, size: 17, color: c.destructive),
            ],
          ),
        ),
      ),
    );
  }
}
