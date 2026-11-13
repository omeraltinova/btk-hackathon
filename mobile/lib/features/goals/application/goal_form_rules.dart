import 'dart:math' as math;

import 'package:cuzdan_kocu/core/format/date_format.dart';
import 'package:cuzdan_kocu/core/format/money.dart';

final RegExp _percentPattern = RegExp(r'^\d{1,2}(\.\d{1,2})?$');

/// A Turkish amount typed by the user (`1.250,50`), as kuruş. Null when blank, invalid or negative.
int? parseGoalAmount(String raw) {
  final kurus = Money.parseInput(raw);
  return kurus == null || kurus < 0 ? null : kurus;
}

/// A reduction percentage between 1 and 50, as an API decimal string. Accepts `15` and `12,5`.
String? parseReductionPercent(String raw) {
  final text = raw.trim().replaceAll(',', '.');
  if (!_percentPattern.hasMatch(text)) return null;
  final value = double.tryParse(text);
  return value == null || value < 1 || value > 50 ? null : text;
}

/// Istanbul calendar date [months] from today, clamped to the last day of a shorter month.
DateTime wallDateAfterMonths(int months) {
  final today = istanbulNow();
  final monthIndex = today.month - 1 + months;
  final year = today.year + monthIndex ~/ 12;
  final month = monthIndex % 12 + 1;
  final lastDay = DateTime(year, month + 1, 0).day;
  return DateTime(year, month, math.min(today.day, lastDay));
}

/// The monthly contribution the backend uses when none is given: the remaining amount
/// divided by the months to the target (30-day blocks, rounded half up, at least one).
/// Returns kuruş, or 0 when nothing remains.
int suggestedMonthlyContributionKurus({
  required int targetKurus,
  required int currentKurus,
  required DateTime targetDate,
  required DateTime now,
}) {
  final remaining = targetKurus - currentKurus;
  if (remaining <= 0) return 0;
  final deadline = fromIstanbulWallClock(
    DateTime(targetDate.year, targetDate.month, targetDate.day, 12),
  );
  final days = math.max(deadline.difference(now.toUtc()).inDays, 1);
  final months = math.max((days + 15) ~/ 30, 1);
  return (2 * remaining + months) ~/ (2 * months);
}
