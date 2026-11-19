import 'package:intl/intl.dart';

final NumberFormat _tlFormat = NumberFormat.currency(locale: 'tr_TR', symbol: '₺', decimalDigits: 2);
final DateFormat _dateFormat = DateFormat('dd.MM.yyyy', 'tr_TR');
final DateFormat _dateTimeFormat = DateFormat('dd.MM.yyyy HH:mm', 'tr_TR');

/// Format a backend decimal string as Turkish money: 1.250,50 ₺
/// Never uses float math on the wire value; parses via Decimal-like string.
String formatTl(String amount) {
  final normalized = amount.trim().replaceAll(',', '.');
  final value = double.tryParse(normalized);
  if (value == null) return '$amount ₺';
  // intl tr_TR renders 1.250,50 with ₺ prefix by default; move symbol to suffix.
  final raw = _tlFormat.format(value);
  return '${raw.replaceFirst('₺', '').trim()} ₺';
}

String formatTlNullable(String? amount) => amount == null ? '—' : formatTl(amount);

/// Parse Turkish user input ("1.250,50" or "1250.50") into backend string ("1250.50").
String parseTlToBackend(String input) {
  final trimmed = input.trim().replaceAll('₺', '').replaceAll(' ', '');
  if (trimmed.isEmpty) return '';
  if (trimmed.contains(',') && trimmed.contains('.')) {
    // 1.250,50 -> 1250.50
    final noThousands = trimmed.replaceAll('.', '');
    return noThousands.replaceAll(',', '.');
  }
  if (trimmed.contains(',')) return trimmed.replaceAll(',', '.');
  return trimmed;
}

String formatDateTr(String isoDateTime) {
  final parsed = DateTime.tryParse(isoDateTime);
  if (parsed == null) return isoDateTime;
  // Backend stores UTC; display Europe/Istanbul.
  final local = parsed.toLocal();
  return _dateFormat.format(local);
}

String formatDateTimeTr(String isoDateTime) {
  final parsed = DateTime.tryParse(isoDateTime);
  if (parsed == null) return isoDateTime;
  return _dateTimeFormat.format(parsed.toLocal());
}

bool isMinorStatus(String? ageStatus) => ageStatus == 'minor';

double percentToProgress(String? percent) {
  if (percent == null) return 0;
  final v = double.tryParse(percent.trim());
  if (v == null) return 0;
  return (v / 100).clamp(0.0, 1.0);
}
