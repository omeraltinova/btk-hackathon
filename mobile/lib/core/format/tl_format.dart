/// Turkish money and date formatting helpers.
library;
///
/// Mirrors `frontend/lib/format.ts` exactly so the mobile app renders the same
/// `1.250,50 ₺` and `gg.aa.yyyy` surfaces the web client produces (İK-2, İK-3,
/// master plan §6). Backend amounts arrive as decimal-point strings; all
/// arithmetic is done in kuruş (integer cents) so no float ever touches money.

/// Parse an API amount string ("1250.50" or "-1250.50" or Turkish "1.250,50")
/// into integer kuruş.
int amountToKurus(String amount) {
  var trimmed = amount.trim();
  if (trimmed.isEmpty) return 0;
  final sign = trimmed.startsWith('-') ? -1 : 1;
  trimmed = trimmed.replaceFirst('-', '');
  // Accept Turkish-formatted input: strip thousand dots, comma → point.
  if (trimmed.contains(',')) {
    trimmed = trimmed.replaceAll('.', '').replaceAll(',', '.');
  }
  final parts = trimmed.split('.');
  final lira = int.tryParse(parts[0]) ?? 0;
  final fraction = parts.length > 1 ? parts[1] : '';
  final kurus = int.tryParse(fraction.padRight(2, '0').substring(0, 2)) ?? 0;
  return sign * (lira * 100 + kurus);
}

int transactionAmountToKurus(String amount, String type) {
  final value = amountToKurus(amount);
  return type == 'income' ? value : -value;
}

String _groupThousands(int value) {
  final digits = value.toString();
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    final remaining = digits.length - i;
    buffer.write(digits[i]);
    if (remaining > 1 && remaining % 3 == 1) buffer.write('.');
  }
  return buffer.toString();
}

/// Format integer kuruş as `1.250,50 ₺` (dot thousands, comma decimals).
String formatKurus(int kurusValue) {
  final sign = kurusValue < 0 ? '-' : '';
  final absolute = kurusValue.abs();
  final lira = absolute ~/ 100;
  final kurus = (absolute % 100).toString().padLeft(2, '0');
  return '$sign${_groupThousands(lira)},$kurus ₺';
}

/// Format a backend decimal string as `1.250,50 ₺`.
String formatAmount(String amount) => formatKurus(amountToKurus(amount));

/// Format a transaction amount with its sign convention (expense negative).
String formatTransactionAmount(String amount, String type) =>
    formatKurus(transactionAmountToKurus(amount, type));

/// Europe/Istanbul is fixed UTC+3 (no DST since 2016), so a constant offset is
/// correct for all user-facing rendering.
const Duration istanbulOffset = Duration(hours: 3);

DateTime toIstanbul(DateTime value) => value.toUtc().add(istanbulOffset);

DateTime? parseApiDateTime(String? value) {
  if (value == null || value.isEmpty) return null;
  return DateTime.tryParse(value);
}

/// `gg.aa.yyyy` in Europe/Istanbul.
String formatDateTR(String? isoValue) {
  final parsed = parseApiDateTime(isoValue);
  if (parsed == null) return '';
  final local = toIstanbul(parsed);
  final d = local.day.toString().padLeft(2, '0');
  final m = local.month.toString().padLeft(2, '0');
  return '$d.$m.${local.year}';
}

/// `gg.aa.yyyy ss:dd` in Europe/Istanbul.
String formatDateTimeTR(String? isoValue) {
  final parsed = parseApiDateTime(isoValue);
  if (parsed == null) return '';
  final local = toIstanbul(parsed);
  final d = local.day.toString().padLeft(2, '0');
  final m = local.month.toString().padLeft(2, '0');
  final hh = local.hour.toString().padLeft(2, '0');
  final mm = local.minute.toString().padLeft(2, '0');
  return '$d.$m.${local.year} $hh:$mm';
}

/// `aaaa-bb-gg` (ISO date) in Europe/Istanbul — for date inputs/pickers.
String formatDateIso(String? isoValue) {
  final parsed = parseApiDateTime(isoValue);
  if (parsed == null) return '';
  final local = toIstanbul(parsed);
  final m = local.month.toString().padLeft(2, '0');
  final d = local.day.toString().padLeft(2, '0');
  return '${local.year}-$m-$d';
}

String formatPercentTR(String? value) {
  if (value == null) return 'Karşılaştırma yok';
  final numeric = double.tryParse(value.replaceAll(',', '.'));
  if (numeric == null) return 'Karşılaştırma yok';
  final sign = numeric > 0 ? '+' : '';
  final rounded = numeric.abs() % 1 == 0
      ? numeric.toStringAsFixed(0)
      : numeric.toStringAsFixed(1).replaceAll('.', ',');
  return '$sign$rounded%';
}

/// Convert a user-typed Turkish amount ("1.250,50" / "1250,50" / "1250.50")
/// into the API's decimal-point string. Returns null when unparseable.
String? normalizeAmountInput(String input) {
  final trimmed = input.trim();
  if (trimmed.isEmpty) return null;
  var normalized = trimmed.replaceAll('₺', '').replaceAll('TL', '').trim();
  if (normalized.contains(',')) {
    normalized = normalized.replaceAll('.', '').replaceAll(',', '.');
  }
  final value = double.tryParse(normalized);
  if (value == null || value < 0) return null;
  return value.toStringAsFixed(2);
}
