import 'package:intl/intl.dart';

/// Turkish locale, Europe/Istanbul (UTC+3 permanent), and integer-kurus
/// monetary formatting utilities matching the web app and backend invariants
/// (İK-2: never float for money, İK-3: UTC in DB, Europe/Istanbul for display).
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

/// Turkish-aware lowercase folding (`I` -> `ı`, `İ` -> `i`).
String turkishLower(String input) {
  return input.replaceAll('İ', 'i').replaceAll('I', 'ı').toLowerCase();
}

/// Turkish-aware uppercase folding (`i` -> `İ`, `ı` -> `I`).
String turkishUpper(String input) {
  return input.replaceAll('i', 'İ').replaceAll('ı', 'I').toUpperCase();
}

/// Turkish-aware sentence-case capitalization.
String turkishCapitalize(String input) {
  final trimmed = input.trim();
  if (trimmed.isEmpty) return trimmed;
  final first = trimmed[0];
  final upperFirst = switch (first) {
    'i' => 'İ',
    'ı' => 'I',
    _ => first.toUpperCase(),
  };
  return '$upperFirst${trimmed.substring(1)}';
}

/// Converts a decimal string (e.g., `"1250.50"`, `"-450,00"`) into integer
/// kuruş (1 TL = 100 kuruş) without floating-point rounding drift.
int amountToKurus(String? amount) {
  if (amount == null) return 0;
  final trimmed = amount.trim();
  if (trimmed.isEmpty) return 0;
  final sign = trimmed.startsWith('-') ? -1 : 1;
  var normalized = trimmed.replaceFirst('-', '');
  if (normalized.contains(',') && normalized.contains('.')) {
    normalized = normalized.replaceAll('.', '').replaceAll(',', '.');
  } else {
    normalized = normalized.replaceAll(',', '.');
  }
  final parts = normalized.split('.');
  final whole = int.tryParse(parts[0]) ?? 0;
  final fracRaw = parts.length > 1 ? parts[1] : '';
  final fracPadded = fracRaw.padRight(2, '0').substring(0, 2);
  final kurus = int.tryParse(fracPadded) ?? 0;
  return sign * (whole * 100 + kurus);
}

int transactionAmountToKurus(String amount, String type) {
  final value = amountToKurus(amount);
  return type == 'income' ? value : -value;
}

String _formatGroupedInt(int number) {
  final digits = number.abs().toString();
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    final remaining = digits.length - i;
    if (i > 0 && remaining % 3 == 0) {
      buffer.write('.');
    }
    buffer.write(digits[i]);
  }
  return buffer.toString();
}

/// Renders integer kuruş as `1.250,50 ₺` or `-450,00 ₺`.
String formatKurus(int value) {
  final sign = value < 0 ? '-' : '';
  final absolute = value.abs();
  final lira = absolute ~/ 100;
  final kurus = (absolute % 100).toString().padLeft(2, '0');
  return '$sign${_formatGroupedInt(lira)},$kurus ₺';
}

/// Renders a transaction amount signed by its type (`income` positive, `expense` negative).
String formatTransactionAmount(String amount, String type) {
  return formatKurus(transactionAmountToKurus(amount, type));
}

/// Renders a chart double value as `1.250,50 ₺` for chart tooltips/legends.
String formatTryDouble(double value) {
  final kurus = (value * 100).round();
  return formatKurus(kurus);
}

/// Converts any [DateTime] to Europe/Istanbul wall-clock components (UTC+3).
DateTime toIstanbulWallClock(DateTime dt) {
  final utc = dt.isUtc ? dt : dt.toUtc();
  return utc.add(_istanbulOffset);
}

/// Current Europe/Istanbul wall-clock time.
DateTime istanbulNow() => toIstanbulWallClock(DateTime.now().toUtc());

/// Parses an ISO-8601 date or datetime string safely.
DateTime? tryParseIsoDateTime(String? value) {
  if (value == null || value.trim().isEmpty) return null;
  final trimmed = value.trim();
  // Pure date YYYY-MM-DD -> treat as Istanbul midday to avoid date shifting.
  if (RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(trimmed)) {
    final parts = trimmed.split('-');
    return DateTime.utc(
      int.parse(parts[0]),
      int.parse(parts[1]),
      int.parse(parts[2]),
      9,
      0,
    );
  }
  return DateTime.tryParse(trimmed);
}

/// Formats an ISO string as `gg.aa.yyyy` in Europe/Istanbul timezone.
String formatDateTR(String value) {
  final parsed = tryParseIsoDateTime(value);
  if (parsed == null) return value;
  final tr = toIstanbulWallClock(parsed);
  final dd = tr.day.toString().padLeft(2, '0');
  final mm = tr.month.toString().padLeft(2, '0');
  final yyyy = tr.year.toString().padLeft(4, '0');
  return '$dd.$mm.$yyyy';
}

/// Formats a [DateTime] as `gg.aa.yyyy` in Europe/Istanbul timezone.
String formatDateTimeObjDateTR(DateTime dt) {
  final tr = toIstanbulWallClock(dt);
  final dd = tr.day.toString().padLeft(2, '0');
  final mm = tr.month.toString().padLeft(2, '0');
  final yyyy = tr.year.toString().padLeft(4, '0');
  return '$dd.$mm.$yyyy';
}

/// Formats an ISO string as `gg.aa.yyyy SS:dd` in Europe/Istanbul timezone.
String formatDateTimeTR(String value) {
  final parsed = tryParseIsoDateTime(value);
  if (parsed == null) return value;
  final tr = toIstanbulWallClock(parsed);
  final dd = tr.day.toString().padLeft(2, '0');
  final mm = tr.month.toString().padLeft(2, '0');
  final yyyy = tr.year.toString().padLeft(4, '0');
  final hh = tr.hour.toString().padLeft(2, '0');
  final min = tr.minute.toString().padLeft(2, '0');
  return '$dd.$mm.$yyyy $hh:$min';
}

/// Formats local form DateTime as `gg.aa.yyyy SS:dd`.
String formatLocalDateTimeTR(DateTime dt) {
  final dd = dt.day.toString().padLeft(2, '0');
  final mm = dt.month.toString().padLeft(2, '0');
  final yyyy = dt.year.toString().padLeft(4, '0');
  final hh = dt.hour.toString().padLeft(2, '0');
  final min = dt.minute.toString().padLeft(2, '0');
  return '$dd.$mm.$yyyy $hh:$min';
}

/// Formats an ISO date/datetime as `Mayıs 2026` (Europe/Istanbul).
String formatMonthYearTR(String value) {
  final parsed = tryParseIsoDateTime(value);
  if (parsed == null) return value;
  final tr = toIstanbulWallClock(parsed);
  return '${_turkishMonths[tr.month - 1]} ${tr.year}';
}

/// Formats a `YYYY-MM` key as `Mayıs 2026`.
String formatMonthKeyTR(String yearMonth) {
  final parts = yearMonth.split('-');
  if (parts.length != 2) return yearMonth;
  final year = int.tryParse(parts[0]);
  final month = int.tryParse(parts[1]);
  if (year == null || month == null || month < 1 || month > 12) {
    return yearMonth;
  }
  return '${_turkishMonths[month - 1]} $year';
}

/// Returns `YYYY-MM-DD` in Europe/Istanbul timezone for inclusive range filtering.
String istanbulDateKey(String isoValue) {
  final parsed = tryParseIsoDateTime(isoValue);
  if (parsed == null) return '';
  final tr = toIstanbulWallClock(parsed);
  final yyyy = tr.year.toString().padLeft(4, '0');
  final mm = tr.month.toString().padLeft(2, '0');
  final dd = tr.day.toString().padLeft(2, '0');
  return '$yyyy-$mm-$dd';
}

/// Returns `YYYY-MM` in Europe/Istanbul timezone for monthly grouping.
String istanbulMonthKey(String isoValue) {
  final key = istanbulDateKey(isoValue);
  return key.length >= 7 ? key.substring(0, 7) : '';
}

/// Formats a date key `YYYY-MM-DD` as `gg.aa.yyyy`.
String formatDateKeyTR(String dateKey) {
  final parts = dateKey.split('-');
  if (parts.length != 3) return dateKey;
  return '${parts[2]}.${parts[1]}.${parts[0]}';
}

/// Formats a [DateTime] as `YYYY-MM-DD` (for date-only API payloads).
String formatIsoDateOnly(DateTime dt) {
  final yyyy = dt.year.toString().padLeft(4, '0');
  final mm = dt.month.toString().padLeft(2, '0');
  final dd = dt.day.toString().padLeft(2, '0');
  return '$yyyy-$mm-$dd';
}

/// Converts a local [DateTime] to a timezone-aware UTC ISO-8601 string (`...Z`).
String toUtcIsoString(DateTime dt) => dt.toUtc().toIso8601String();

/// Formats next Monday label for the weekly email summary preference, e.g., `Pazartesi, 25 Mayıs`.
String nextMondayLabelTR([DateTime? from]) {
  final now = toIstanbulWallClock((from ?? DateTime.now()).toUtc());
  final daysUntilMonday = ((DateTime.monday - now.weekday) + 7) % 7;
  final delta = daysUntilMonday == 0 ? 7 : daysUntilMonday;
  final next = DateTime.utc(now.year, now.month, now.day + delta);
  final weekday = _turkishWeekdays[next.weekday - 1];
  final day = next.day.toString().padLeft(2, '0');
  final month = _turkishMonths[next.month - 1];
  return '$weekday, $day $month';
}

/// Formats a signed percentage change (`+12,5%` / `-4%` / `Karşılaştırma yok`).
String formatPercentTR(String? value) {
  if (value == null) return 'Karşılaştırma yok';
  final numeric = double.tryParse(value.replaceAll(',', '.'));
  if (numeric == null || !numeric.isFinite) return value;
  final sign = numeric > 0 ? '+' : '';
  final formatted = NumberFormat('#,##0.#', 'tr_TR').format(numeric);
  return '$sign$formatted%';
}

/// Formats a plain percentage (`%42,5`).
String formatPlainPercentTR(String? value, {String fallback = '%0'}) {
  if (value == null) return fallback;
  final numeric = double.tryParse(value.replaceAll(',', '.'));
  if (numeric == null || !numeric.isFinite) return '%$value';
  final formatted = NumberFormat('#,##0.#', 'tr_TR').format(numeric);
  return '%$formatted';
}

/// Formats a date YYYYMMDD stamp in Europe/Istanbul for ZIP filenames.
String istanbulFileDateStamp() {
  final now = istanbulNow();
  final yyyy = now.year.toString().padLeft(4, '0');
  final mm = now.month.toString().padLeft(2, '0');
  final dd = now.day.toString().padLeft(2, '0');
  return '$yyyy$mm$dd';
}

/// Builds `(start, end)` `YYYY-MM-DD` range for a calendar month offset (`0` = this month, `-1` = last month).
(String, String) istanbulCalendarMonthRange({int monthOffset = 0}) {
  final now = istanbulNow();
  final start = DateTime.utc(now.year, now.month + monthOffset, 1);
  final end = DateTime.utc(start.year, start.month + 1, 0);
  return (formatIsoDateOnly(start), formatIsoDateOnly(end));
}

/// Builds `(start, end)` `YYYY-MM-DD` range for last 3 months (inclusive of current month).
(String, String) istanbulLast3MonthsRange() {
  final now = istanbulNow();
  final start = DateTime.utc(now.year, now.month - 2, 1);
  final end = DateTime.utc(now.year, now.month + 1, 0);
  return (formatIsoDateOnly(start), formatIsoDateOnly(end));
}
