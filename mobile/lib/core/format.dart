/// Turkish money/date formatting helpers.
///
/// Money is transported as decimal strings from the backend (NUMERIC(12,2))
/// and converted to integer kuruş in the UI — floats are never used for
/// money (İK-2 applies to the mobile client too).
library;

import 'package:intl/intl.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// Parses a backend decimal string ("1250.50", "-450,00", "1.247,50 ₺")
/// into integer kuruş. Returns 0 for null/empty values.
int amountToKurus(String? amount) {
  if (amount == null) return 0;
  var trimmed = amount.trim();
  if (trimmed.isEmpty) return 0;
  var sign = 1;
  if (trimmed.startsWith('-')) {
    sign = -1;
    trimmed = trimmed.substring(1);
  } else if (trimmed.startsWith('+')) {
    trimmed = trimmed.substring(1);
  }
  // Strip currency markers and spaces.
  trimmed = trimmed.replaceAll('₺', '').replaceAll('TL', '').trim();
  final hasComma = trimmed.contains(',');
  final hasDot = trimmed.contains('.');
  if (hasComma && hasDot) {
    // Turkish style "1.247,50" — dots are thousands separators.
    trimmed = trimmed.replaceAll('.', '').replaceAll(',', '.');
  } else if (hasComma) {
    trimmed = trimmed.replaceAll(',', '.');
  } else if (hasDot) {
    // Could be "1.000" (thousands) or "1000.5" (decimal). If the fraction
    // part has exactly 3 digits and no other dots, treat as thousands sep
    // only when the backend style is unknown — backend always sends plain
    // "1234.56" decimals, so treat dot as decimal separator.
  }
  final match = RegExp(r'^(\d+)(?:\.(\d+))?$').firstMatch(trimmed);
  if (match == null) return 0;
  final whole = int.tryParse(match.group(1)!) ?? 0;
  final fraction = (match.group(2) ?? '').padRight(3, '0');
  final cents = int.parse(fraction.substring(0, 2));
  final roundUp = int.parse(fraction[2]) >= 5 ? 1 : 0;
  return sign * (whole * 100 + cents + roundUp);
}

/// Applies the income/expense sign convention used by the web client.
int transactionAmountToKurus(String? amount, String type) {
  final value = amountToKurus(amount);
  return type == 'income' ? value : -value;
}

final NumberFormat _liraFormat = NumberFormat('#,##0', 'tr_TR');

/// Formats integer kuruş as `1.250,50 ₺` (Bölüm 6 money format).
String formatKurus(int kurus) {
  final sign = kurus < 0 ? '-' : '';
  final abs = kurus.abs();
  final lira = abs ~/ 100;
  final kuruPart = (abs % 100).toString().padLeft(2, '0');
  return '$sign${_liraFormat.format(lira)},$kuruPart ₺';
}

String formatTransactionAmount(String? amount, String type) {
  return formatKurus(transactionAmountToKurus(amount, type));
}

/// Formats a backend decimal string directly, keeping its sign.
String formatAmount(String? amount) => formatKurus(amountToKurus(amount));

// A UTC DateTime here represents wall-clock fields, not an instant. Keeping
// the fields independent of the device zone also avoids local DST adjustments.
final tz.Location _istanbul = (() {
  tzdata.initializeTimeZones();
  return tz.getLocation('Europe/Istanbul');
})();

DateTime istanbulWallFromInstant(DateTime instant) {
  final zoned = tz.TZDateTime.from(instant, _istanbul);
  return DateTime.utc(
    zoned.year,
    zoned.month,
    zoned.day,
    zoned.hour,
    zoned.minute,
    zoned.second,
    zoned.millisecond,
    zoned.microsecond,
  );
}

DateTime istanbulNow() => istanbulWallFromInstant(DateTime.now());

/// ISO week containing an instant in the Istanbul calendar.
String istanbulIsoWeekId(DateTime instant) {
  final wall = istanbulWallFromInstant(instant);
  final day = DateTime.utc(wall.year, wall.month, wall.day);
  final thursday = day.add(Duration(days: 4 - day.weekday));
  final yearStart = DateTime.utc(thursday.year, 1, 1);
  final week = (thursday.difference(yearStart).inDays ~/ 7) + 1;
  return '${thursday.year}-W${week.toString().padLeft(2, '0')}';
}

/// Converts an ISO timestamp to Istanbul wall fields. Date-only values are
/// calendar dates and must not move across time zones.
DateTime? istanbulWallTime(String? iso) {
  if (iso == null || iso.isEmpty) return null;
  final parsed = DateTime.tryParse(iso);
  if (parsed == null) return null;
  if (RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(iso)) {
    return DateTime.utc(parsed.year, parsed.month, parsed.day);
  }
  return istanbulWallFromInstant(parsed);
}

/// Converts date-picker wall fields in Istanbul to their actual UTC instant.
DateTime istanbulWallToUtc(DateTime wall) => tz.TZDateTime(
  _istanbul,
  wall.year,
  wall.month,
  wall.day,
  wall.hour,
  wall.minute,
  wall.second,
  wall.millisecond,
  wall.microsecond,
).toUtc();

/// Formats an ISO timestamp as `gg.aa.yyyy` in Europe/Istanbul.
String formatDateTr(String? iso) {
  if (iso == null || iso.isEmpty) return '-';
  final local = istanbulWallTime(iso);
  if (local == null) return '-';
  return '${local.day.toString().padLeft(2, '0')}.${local.month.toString().padLeft(2, '0')}.${local.year}';
}

/// Formats an ISO timestamp as `gg.aa.yyyy HH:mm` in local time.
String formatDateTimeTr(String? iso) {
  if (iso == null || iso.isEmpty) return '-';
  final local = istanbulWallTime(iso);
  if (local == null) return '-';
  return '${formatDateTr(iso)} ${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
}

/// Formats a percentage string from the backend ("12.50") as `+%12,5`.
String formatPercentTr(String? value) {
  if (value == null) return 'Karşılaştırma yok';
  final numeric = double.tryParse(value.replaceAll(',', '.')) ?? 0;
  final sign = numeric > 0 ? '+' : (numeric < 0 ? '-' : '');
  final abs = numeric.abs();
  final formatted = abs == abs.roundToDouble()
      ? abs.toInt().toString()
      : NumberFormat('0.0', 'tr_TR').format(abs);
  return '$sign%$formatted';
}

/// Formats 0..1 usage score as `0.35` style Turkish text.
String formatUsageScore(String? score) {
  final numeric = double.tryParse(score ?? '');
  if (numeric == null) return '-';
  return NumberFormat('0.0#', 'tr_TR').format(numeric);
}
