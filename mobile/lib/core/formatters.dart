import 'package:intl/intl.dart';

/// Turkish money / date / percent formatting.
///
/// Mirrors `frontend/lib/format.ts` exactly:
/// - Money: `1.250,50 ₺` (period thousands, comma decimals, space + ₺ suffix)
/// - Dates: `gg.aa.yyyy` in Europe/Istanbul time
/// - Percents: tr-TR with at most 1 fraction digit, explicit `+` for positives.
///
/// Money travels as decimal strings (never float); kurus (1/100 ₺) is the
/// integer unit for arithmetic.
final NumberFormat _liraFormat = NumberFormat('#,##0', 'tr_TR');
final NumberFormat _percentFormat =
    NumberFormat.decimalPattern('tr_TR')..maximumFractionDigits = 1;

/// Parses a decimal money string ("1250.50", "-450,00") into integer kurus.
int amountToKurus(String amount) {
  final trimmed = amount.trim();
  final sign = trimmed.startsWith('-') ? -1 : 1;
  final normalized = trimmed.replaceAll('-', '').replaceAll(',', '.');
  final parts = normalized.split('.');
  final lira = int.tryParse(parts[0].isEmpty ? '0' : parts[0]) ?? 0;
  final fraction = parts.length > 1 ? parts[1] : '';
  final kurus =
      int.tryParse(fraction.padRight(2, '0').substring(0, 2)) ?? 0;
  return sign * (lira * 100 + kurus);
}

/// Formats integer kurus as `1.250,50 ₺` (or `-450,00 ₺` for negatives).
String formatKurus(int value) {
  final sign = value < 0 ? '-' : '';
  final absolute = value.abs();
  final lira = absolute ~/ 100;
  final kurus = (absolute % 100).toString().padLeft(2, '0');
  return '$sign${_liraFormat.format(lira)},$kurus ₺';
}

/// Formats a decimal money string directly as `1.250,50 ₺`.
String formatAmount(String amount) => formatKurus(amountToKurus(amount));

/// Formats a transaction amount with income/expense sign semantics.
String formatTransactionAmount(String amount, String type) {
  final value = amountToKurus(amount);
  return formatKurus(type == 'income' ? value : -value);
}

/// Parses Turkish user input ("1.250,50", "1250.5", "100") into a canonical
/// decimal string ("1250.50") for API payloads. Returns null when invalid.
String? parseMoneyInput(String raw) {
  var cleaned = raw.trim().replaceAll('₺', '').replaceAll(' ', '');
  if (cleaned.isEmpty) return null;
  // If both separators exist, the last one is the decimal separator.
  final lastDot = cleaned.lastIndexOf('.');
  final lastComma = cleaned.lastIndexOf(',');
  String normalized;
  if (lastDot >= 0 && lastComma >= 0) {
    if (lastComma > lastDot) {
      normalized = cleaned.replaceAll('.', '').replaceAll(',', '.');
    } else {
      normalized = cleaned.replaceAll(',', '');
    }
  } else if (lastComma >= 0) {
    normalized = cleaned.replaceAll('.', '').replaceAll(',', '.');
  } else {
    normalized = cleaned;
  }
  final value = double.tryParse(normalized);
  if (value == null || value <= 0) return null;
  return value.toStringAsFixed(2);
}

/// Formats an ISO-8601 instant as `gg.aa.yyyy` in Europe/Istanbul time.
String formatDateTR(String isoValue) {
  final instant = DateTime.parse(isoValue).toUtc();
  // Europe/Istanbul is fixed UTC+3 (no DST since 2016).
  final local = instant.add(const Duration(hours: 3));
  final day = local.day.toString().padLeft(2, '0');
  final month = local.month.toString().padLeft(2, '0');
  return '$day.$month.${local.year}';
}

/// Formats an ISO-8601 instant as `gg.aa.yyyy HH:mm` in Europe/Istanbul time.
String formatDateTimeTR(String isoValue) {
  final instant = DateTime.parse(isoValue).toUtc();
  final local = instant.add(const Duration(hours: 3));
  final hour = local.hour.toString().padLeft(2, '0');
  final minute = local.minute.toString().padLeft(2, '0');
  return '${formatDateTR(isoValue)} $hour:$minute';
}

/// Formats a [DateTime] picked locally as `gg.aa.yyyy`.
String formatPickedDate(DateTime date) {
  final day = date.day.toString().padLeft(2, '0');
  final month = date.month.toString().padLeft(2, '0');
  return '$day.$month.${date.year}';
}

/// Formats a percent string ("12.5") as "+%12,5"-style tr-TR output.
/// Null (no comparison) renders as "Karşılaştırma yok".
String formatPercentTR(String? value) {
  if (value == null) return 'Karşılaştırma yok';
  final numeric = double.tryParse(value.replaceAll(',', '.')) ?? 0;
  final sign = numeric > 0 ? '+' : '';
  return '$sign${_percentFormat.format(numeric)}%';
}
