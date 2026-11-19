/// ISO-8601 week identifier (`YYYY-WNN`) matching `WeeklyQuizCard.tsx`.
String getIsoWeekId(DateTime date) {
  final target = DateTime.utc(date.year, date.month, date.day);
  final dayNumber = (target.weekday - 1) % 7; // Monday = 0 .. Sunday = 6
  final thursday = target.add(Duration(days: 3 - dayNumber));
  final firstThursday = DateTime.utc(thursday.year, 1, 4);
  final firstDayNumber = (firstThursday.weekday - 1) % 7;
  final weekNumber =
      1 +
      ((thursday.difference(firstThursday).inDays - 3 + firstDayNumber) / 7)
          .round();
  return '${thursday.year}-W${weekNumber.toString().padLeft(2, '0')}';
}

int weekIndexFromId(String weekId) {
  final match = RegExp(r'W(\d{1,2})').firstMatch(weekId);
  if (match == null) return 0;
  return int.tryParse(match.group(1) ?? '') ?? 0;
}
