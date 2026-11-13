import 'package:cuzdan_kocu/core/format/date_format.dart';

/// Quick ranges on the range card, in the web's order.
enum DateRangePreset { thisMonth, lastMonth, last3Months, all }

/// Inclusive Istanbul calendar range as `yyyy-MM-dd` strings. An empty side is open.
final class IncomeExpenseDateRange {
  const IncomeExpenseDateRange({this.start = '', this.end = ''});

  final String start;
  final String end;

  bool get isUnbounded => start.isEmpty && end.isEmpty;

  bool get isInverted => start.isNotEmpty && end.isNotEmpty && start.compareTo(end) > 0;

  bool containsDay(String dayKey) =>
      (start.isEmpty || dayKey.compareTo(start) >= 0) &&
      (end.isEmpty || dayKey.compareTo(end) <= 0);

  IncomeExpenseDateRange copyWith({String? start, String? end}) =>
      IncomeExpenseDateRange(start: start ?? this.start, end: end ?? this.end);

  @override
  bool operator ==(Object other) =>
      other is IncomeExpenseDateRange && other.start == start && other.end == end;

  @override
  int get hashCode => Object.hash(start, end);
}

IncomeExpenseDateRange dateRangeForPreset(DateRangePreset preset, DateTime now) {
  final today = toIstanbulWallClock(now);
  return switch (preset) {
    DateRangePreset.thisMonth => _monthRange(today.year, today.month),
    DateRangePreset.lastMonth => _monthRange(today.year, today.month - 1),
    DateRangePreset.last3Months => IncomeExpenseDateRange(
      start: toApiDate(DateTime(today.year, today.month - 2, 1)),
      end: _monthRange(today.year, today.month).end,
    ),
    DateRangePreset.all => const IncomeExpenseDateRange(),
  };
}

IncomeExpenseDateRange _monthRange(int year, int month) {
  final first = DateTime(year, month, 1);
  final last = DateTime(first.year, first.month + 1, 0);
  return IncomeExpenseDateRange(start: toApiDate(first), end: toApiDate(last));
}
