import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:cuzdan_kocu/core/storage/app_preferences.dart';
import 'package:cuzdan_kocu/features/learn/application/weekly_quiz_questions.dart';

/// Same key as the web (`cuzdan-kocu.weekly-quiz`).
const String weeklyQuizStorageKey = 'cuzdan-kocu.weekly-quiz';

typedef IsoWeek = ({int year, int week});

/// ISO-8601 week of a calendar day. The year is the year of the week's Thursday.
IsoWeek isoWeekOf(DateTime day) {
  final date = DateTime.utc(day.year, day.month, day.day);
  final thursday = date.add(Duration(days: DateTime.thursday - date.weekday));
  final jan4 = DateTime.utc(thursday.year, DateTime.january, 4);
  final week = 1 + (thursday.difference(jan4).inDays - 3 + (jan4.weekday - 1)) ~/ 7;
  return (year: thursday.year, week: week);
}

String isoWeekId(IsoWeek week) => '${week.year}-W${week.week.toString().padLeft(2, '0')}';

/// One question per ISO week, rotated by week number as on the web.
WeeklyQuizQuestion weeklyQuizQuestionFor(IsoWeek week) =>
    weeklyQuizQuestions[week.week % weeklyQuizQuestions.length];

class WeeklyQuizAnswer {
  const WeeklyQuizAnswer({
    required this.weekId,
    required this.answeredIndex,
    required this.correct,
  });

  final String weekId;
  final int answeredIndex;
  final bool correct;

  static WeeklyQuizAnswer? tryDecode(String raw) {
    final Object? decoded = _tryJsonDecode(raw);
    if (decoded is! Map<String, Object?>) return null;
    final weekId = decoded['weekId'];
    final answeredIndex = decoded['answeredIndex'];
    final correct = decoded['correct'];
    if (weekId is! String || answeredIndex is! int || correct is! bool) return null;
    return WeeklyQuizAnswer(weekId: weekId, answeredIndex: answeredIndex, correct: correct);
  }

  Map<String, Object> toJson() => <String, Object>{
    'weekId': weekId,
    'answeredIndex': answeredIndex,
    'correct': correct,
  };
}

Object? _tryJsonDecode(String raw) {
  try {
    return jsonDecode(raw);
  } on FormatException {
    return null;
  }
}

/// The last weekly answer stored on this device. Only the answer for the current week counts.
class WeeklyQuizController extends Notifier<WeeklyQuizAnswer?> {
  @override
  WeeklyQuizAnswer? build() {
    final raw = ref.read(sharedPreferencesProvider).getString(weeklyQuizStorageKey);
    return raw == null ? null : WeeklyQuizAnswer.tryDecode(raw);
  }

  /// Records the answer for [weekId]. A week accepts one answer; later taps are ignored.
  void answer({required String weekId, required int index, required int correctIndex}) {
    if (state?.weekId == weekId) return;
    final next = WeeklyQuizAnswer(
      weekId: weekId,
      answeredIndex: index,
      correct: index == correctIndex,
    );
    state = next;
    unawaited(
      ref
          .read(sharedPreferencesProvider)
          .setString(weeklyQuizStorageKey, jsonEncode(next.toJson())),
    );
  }
}

final weeklyQuizAnswerProvider = NotifierProvider<WeeklyQuizController, WeeklyQuizAnswer?>(
  WeeklyQuizController.new,
);
