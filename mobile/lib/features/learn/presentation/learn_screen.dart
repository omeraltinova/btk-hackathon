import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:cuzdan_kocu/core/handoff/chat_handoff.dart';
import 'package:cuzdan_kocu/core/widgets/app_page_scaffold.dart';
import 'package:cuzdan_kocu/features/learn/application/learn_catalog.dart';
import 'package:cuzdan_kocu/features/learn/application/learn_progress.dart';
import 'package:cuzdan_kocu/features/learn/presentation/learn_custom_lesson_form.dart';
import 'package:cuzdan_kocu/features/learn/presentation/learn_header.dart';
import 'package:cuzdan_kocu/features/learn/presentation/learn_lesson_widgets.dart';
import 'package:cuzdan_kocu/features/learn/presentation/weekly_quiz_card.dart';

/// Finans Okulu: weekly quiz, custom lesson request, and level-based lessons.
/// A lesson is handed to the chat tab as one message, so the answer renders in chat.
class LearnScreen extends ConsumerStatefulWidget {
  const LearnScreen({super.key});

  @override
  ConsumerState<LearnScreen> createState() => _LearnScreenState();
}

class _LearnScreenState extends ConsumerState<LearnScreen> {
  LearnLevel _activeLevel = LearnLevel.beginner;

  void _startLesson(LearnLesson lesson, {required bool visual}) {
    ref.read(learnProgressProvider.notifier).markStarted(lesson.id);
    ref.read(pendingChatMessageProvider.notifier).queue(learnLessonPrompt(lesson, visual: visual));
    context.go('/chat');
  }

  @override
  Widget build(BuildContext context) {
    final started = ref.watch(learnProgressProvider);
    final startedCount = learnLessons.where((lesson) => started.contains(lesson.id)).length;
    final levelLessons = learnLessons.where((lesson) => lesson.level == _activeLevel);

    return AppPageScaffold(
      title: 'Finans Okulu',
      body: ListView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: <Widget>[
          const WeeklyQuizCard(),
          const SizedBox(height: 16),
          LearnHeader(startedCount: startedCount, nextLesson: learnNextLesson(started)),
          const SizedBox(height: 16),
          const LearnCustomLessonSection(),
          const SizedBox(height: 24),
          LearnLevelChips(
            selected: _activeLevel,
            onSelected: (level) => setState(() => _activeLevel = level),
          ),
          const SizedBox(height: 16),
          for (final lesson in levelLessons) ...<Widget>[
            LearnLessonCard(
              lesson: lesson,
              started: started.contains(lesson.id),
              onStart: () => _startLesson(lesson, visual: false),
              onStartVisual: () => _startLesson(lesson, visual: true),
            ),
            const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }
}
