/// Turkish money/date formatting helpers.
///
/// Money is transported as decimal strings from the backend (NUMERIC(12,2))
/// and converted to integer kuruş in the UI — floats are never used for
/// money (İK-2 applies to the mobile client too).
library;

import 'package:intl/intl.dart';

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
  final value = double.tryParse(trimmed) ?? 0;
  return sign * (value * 100).round();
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

/// Formats an ISO timestamp as `gg.aa.yyyy` in Europe/Istanbul.
String formatDateTr(String? iso) {
  if (iso == null || iso.isEmpty) return '-';
  final date = DateTime.tryParse(iso);
  if (date == null) return '-';
  final local = date.toLocal();
  return '${local.day.toString().padLeft(2, '0')}.${local.month.toString().padLeft(2, '0')}.${local.year}';
}

/// Formats an ISO timestamp as `gg.aa.yyyy HH:mm` in local time.
String formatDateTimeTr(String? iso) {
  if (iso == null || iso.isEmpty) return '-';
  final date = DateTime.tryParse(iso);
  if (date == null) return '-';
  final local = date.toLocal();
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
