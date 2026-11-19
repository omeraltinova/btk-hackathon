/// Europe/Istanbul (UTC+3 permanent offset) date and timestamp formatting helpers.
/// Turkey abolished DST in 2016 and remains permanently on UTC+03:00.
library;

const Duration _istanbulOffset = Duration(hours: 3);

const List<String> _turkishMonths = <String>[
  'Ocak',
  'Şubat',
  'Mart',
  'Nisan',
  'Mayıs',
  'Haziran',
  'Temmuz',
  'Ağustos',
  'Eylül',
  'Ekim',
  'Kasım',
  'Aralık',
];

const List<String> _turkishWeekdays = <String>[
  'Pazartesi',
  'Salı',
  'Çarşamba',
  'Perşembe',
  'Cuma',
  'Cumartesi',
  'Pazar',
];

DateTime istanbulNow() => DateTime.now().toUtc().add(_istanbulOffset);

/// Converts any UTC or zoned DateTime (or ISO string) into a wall-clock DateTime
/// whose `.year`, `.month`, `.day`, `.hour`, `.minute` match Europe/Istanbul time.
DateTime toIstanbulWallClock(DateTime dt) {
  return dt.toUtc().add(_istanbulOffset);
}

/// Converts a wall-clock Europe/Istanbul DateTime back into a UTC DateTime for API calls.
DateTime fromIstanbulWallClock(DateTime wall) {
  return DateTime.utc(
    wall.year,
    wall.month,
    wall.day,
    wall.hour,
    wall.minute,
    wall.second,
    wall.millisecond,
  ).subtract(_istanbulOffset);
}

DateTime? tryParseDateTime(String? raw) {
  if (raw == null || raw.trim().isEmpty) return null;
  final trimmed = raw.trim();
  // Handle date-only strings like "2026-05-18" safely in Istanbul midnight.
  if (RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(trimmed)) {
    final parts = trimmed.split('-').map(int.parse).toList();
    return fromIstanbulWallClock(DateTime.utc(parts[0], parts[1], parts[2]));
  }
  return DateTime.tryParse(trimmed);
}

/// Renders date in `gg.aa.yyyy` (e.g. `18.05.2026`) per master plan rules.
String formatDateTR(String? raw) {
  final dt = tryParseDateTime(raw);
  if (dt == null) return '-';
  final w = toIstanbulWallClock(dt);
  return '${w.day.toString().padLeft(2, '0')}.'
      '${w.month.toString().padLeft(2, '0')}.'
      '${w.year}';
}

String formatDateFromDateTimeTR(DateTime dt) {
  final w = toIstanbulWallClock(dt);
  return '${w.day.toString().padLeft(2, '0')}.'
      '${w.month.toString().padLeft(2, '0')}.'
      '${w.year}';
}

/// Renders `gg.aa.yyyy SS:dd` in Europe/Istanbul.
String formatDateTimeTR(String? raw) {
  final dt = tryParseDateTime(raw);
  if (dt == null) return '-';
  final w = toIstanbulWallClock(dt);
  return '${w.day.toString().padLeft(2, '0')}.'
      '${w.month.toString().padLeft(2, '0')}.'
      '${w.year} '
      '${w.hour.toString().padLeft(2, '0')}:'
      '${w.minute.toString().padLeft(2, '0')}';
}

/// Formats `Mayıs 2026`.
String formatMonthYearTR(DateTime dt) {
  final w = toIstanbulWallClock(dt);
  return '${_turkishMonths[w.month - 1]} ${w.year}';
}

String formatMonthYearFromStringTR(String? raw) {
  final dt = tryParseDateTime(raw);
  if (dt == null) return '';
  return formatMonthYearTR(dt);
}

String formatShortMonthTR(int year, int month) {
  return '${_turkishMonths[month - 1]} ${year.toString().substring(2)}';
}

String formatIsoDateOnly(DateTime wallDate) {
  return '${wallDate.year}-'
      '${wallDate.month.toString().padLeft(2, '0')}-'
      '${wallDate.day.toString().padLeft(2, '0')}';
}

String formatTodayFileStamp() {
  final now = istanbulNow();
  return '${now.year}'
      '${now.month.toString().padLeft(2, '0')}'
      '${now.day.toString().padLeft(2, '0')}';
}

String nextMondayLabelTR() {
  final now = istanbulNow();
  final weekday = now.weekday; // 1 = Mon .. 7 = Sun
  final daysUntilMonday = weekday == 1 ? 7 : 8 - weekday;
  final next = DateTime.utc(now.year, now.month, now.day).add(Duration(days: daysUntilMonday));
  return '${next.day.toString().padLeft(2, '0')} '
      '${_turkishMonths[next.month - 1]} '
      '${_turkishWeekdays[next.weekday - 1]}';
}

/// Computes ISO 8601 week identifier (e.g. `2026-W46`), matching `WeeklyQuizCard.tsx`.
String getIsoWeekId(DateTime dt) {
  final w = toIstanbulWallClock(dt);
  final target = DateTime.utc(w.year, w.month, w.day);
  final dayNumber = (target.weekday + 6) % 7; // Mon=0 .. Sun=6
  final thursday = target.subtract(Duration(days: dayNumber - 3));
  final firstThursday = DateTime.utc(thursday.year, 1, 4);
  final firstThursdayDay = (firstThursday.weekday + 6) % 7;
  final diffDays = thursday.difference(firstThursday).inDays;
  final weekNumber = 1 + ((diffDays - 3 + firstThursdayDay) / 7).round();
  return '${thursday.year}-W${weekNumber.toString().padLeft(2, '0')}';
}

int weekIndexFromId(String weekId) {
  final match = RegExp(r'W(\d{1,2})').firstMatch(weekId);
  if (match == null) return 0;
  return int.tryParse(match.group(1) ?? '0') ?? 0;
}

/// Calculates age in full years from YYYY-MM-DD birth date string.
int? calculateAgeFromIso(String? birthDate) {
  if (birthDate == null || birthDate.trim().isEmpty) return null;
  final parts = birthDate.trim().split('-');
  if (parts.length != 3) return null;
  final year = int.tryParse(parts[0]);
  final month = int.tryParse(parts[1]);
  final day = int.tryParse(parts[2]);
  if (year == null || month == null || day == null) return null;

  final today = istanbulNow();
  var age = today.year - year;
  final hadBirthday = today.month > month || (today.month == month && today.day >= day);
  if (!hadBirthday) age -= 1;
  return age < 0 ? 0 : age;
}

/// Date preset boundaries formatted as `YYYY-MM-DD` in Europe/Istanbul.
({String start, String end}) datePresetRange(String preset) {
  final today = istanbulNow();
  if (preset == 'thisMonth') {
    final start = DateTime.utc(today.year, today.month, 1);
    return (start: formatIsoDateOnly(start), end: formatIsoDateOnly(today));
  }
  if (preset == 'lastMonth') {
    final start = DateTime.utc(today.year, today.month - 1, 1);
    final end = DateTime.utc(today.year, today.month, 0);
    return (start: formatIsoDateOnly(start), end: formatIsoDateOnly(end));
  }
  if (preset == 'last3Months') {
    final start = DateTime.utc(today.year, today.month - 2, 1);
    return (start: formatIsoDateOnly(start), end: formatIsoDateOnly(today));
  }
  return (start: '', end: '');
}

String istanbulMonthKey(String? raw) {
  final dt = tryParseDateTime(raw);
  if (dt == null) return '';
  final w = toIstanbulWallClock(dt);
  return '${w.year}-${w.month.toString().padLeft(2, '0')}';
}

String istanbulDateKey(String? raw) {
  final dt = tryParseDateTime(raw);
  if (dt == null) return '';
  final w = toIstanbulWallClock(dt);
  return formatIsoDateOnly(w);
}
