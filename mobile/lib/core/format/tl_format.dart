/// Turkish money/date formatting helpers.
///
/// Money is handled as integer kuruş (1/100 TL) everywhere in the UI to avoid
/// floating point drift — mirrors the backend `NUMERIC(12,2)` invariant (İK-2).
library;

class TlFormat {
  TlFormat._();

  static const List<String> _months = <String>[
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

  static const List<String> _weekdays = <String>[
    'Pazartesi',
    'Salı',
    'Çarşamba',
    'Perşembe',
    'Cuma',
    'Cumartesi',
    'Pazar',
  ];

  /// Formats a decimal string coming from the API (`"1250.50"`) as
  /// `1.250,50 ₺`.
  static String money(String? amount) {
    final kurus = parseKurus(amount ?? '0');
    return moneyFromKurus(kurus);
  }

  /// Formats a signed transaction amount. Expenses are rendered negative.
  static String transactionAmount(String? amount, String type) {
    final kurus = parseKurus(amount ?? '0');
    return moneyFromKurus(type == 'income' ? kurus : -kurus);
  }

  /// Formats a lira value (double/num) by converting to kuruş first.
  /// Use this for computed totals; use [moneyFromKurus] only for values that
  /// are already in kuruş.
  static String moneyFromLira(num lira) => moneyFromKurus((lira * 100).round());

  static String moneyFromKurus(int kurus, {bool showPlus = false}) {
    final negative = kurus < 0;
    final absolute = kurus.abs();
    final lira = absolute ~/ 100;
    final remainder = (absolute % 100).toString().padLeft(2, '0');
    final sign = negative ? '-' : (showPlus && kurus > 0 ? '+' : '');
    return '$sign${_group(lira.toString())},$remainder ₺';
  }

  /// Parses a user-entered Turkish money string into kuruş.
  ///
  /// Accepts `1.250,50`, `1250.50`, `1.250`, `1250`, `₺`, `TL`, spaces.
  /// Returns `null` when the text cannot be interpreted.
  static int? tryParseKurus(String raw) {
    var text = raw.trim().toLowerCase();
    if (text.isEmpty) return null;
    text = text
        .replaceAll('₺', '')
        .replaceAll('tl', '')
        .replaceAll('try', '')
        .replaceAll(' ', '')
        .replaceAll('\u00a0', '');
    if (text.isEmpty) return null;

    var negative = false;
    if (text.startsWith('-')) {
      negative = true;
      text = text.substring(1);
    } else if (text.startsWith('+')) {
      text = text.substring(1);
    }
    if (text.isEmpty) return null;

    final hasComma = text.contains(',');
    final hasDot = text.contains('.');
    String normalized;
    if (hasComma && hasDot) {
      // Turkish format: dots group thousands, comma is the decimal separator.
      normalized = text.replaceAll('.', '').replaceAll(',', '.');
    } else if (hasComma) {
      normalized = text.replaceAll(',', '.');
    } else if (hasDot) {
      final parts = text.split('.');
      if (parts.length == 2 && parts[1].length == 3 && parts[0].isNotEmpty) {
        // `1.250` is a thousands-grouped integer, not 1.25.
        normalized = parts.join();
      } else {
        normalized = text;
      }
    } else {
      normalized = text;
    }

    if (!RegExp(r'^\d+(\.\d*)?$').hasMatch(normalized)) return null;
    final pieces = normalized.split('.');
    final whole = pieces[0].isEmpty ? '0' : pieces[0];
    var fraction = pieces.length > 1 ? pieces[1] : '';
    if (fraction.length > 2) fraction = fraction.substring(0, 2);
    fraction = fraction.padRight(2, '0');
    final lira = int.tryParse(whole);
    final kurus = int.tryParse(fraction);
    if (lira == null || kurus == null) return null;
    final value = lira * 100 + kurus;
    return negative ? -value : value;
  }

  static int parseKurus(String raw) => tryParseKurus(raw) ?? 0;

  /// API payload string (`"1250.50"`) from a kuruş value.
  static String toApiAmount(int kurus) {
    final negative = kurus < 0;
    final absolute = kurus.abs();
    final lira = absolute ~/ 100;
    final remainder = (absolute % 100).toString().padLeft(2, '0');
    return '${negative ? '-' : ''}$lira.$remainder';
  }

  /// Pre-fills an amount field from an API decimal string (`1250.50` →
  /// `1250,50`).
  static String inputFromApi(String? amount) {
    if (amount == null || amount.isEmpty) return '';
    final kurus = parseKurus(amount);
    final absolute = kurus.abs();
    final lira = absolute ~/ 100;
    final remainder = (absolute % 100).toString().padLeft(2, '0');
    return '${kurus < 0 ? '-' : ''}$lira,$remainder';
  }

  static String percent(String? value) {
    if (value == null || value.isEmpty) return 'Karşılaştırma yok';
    final numeric = double.tryParse(value.replaceAll(',', '.'));
    if (numeric == null) return 'Karşılaştırma yok';
    final sign = numeric > 0 ? '+' : '';
    final absolute = numeric.abs();
    final text = absolute == absolute.roundToDouble()
        ? absolute.round().toString()
        : absolute.toStringAsFixed(1).replaceAll('.', ',');
    return '$sign${numeric < 0 ? '-' : ''}$text%';
  }

  static String percentFromNumber(double value) {
    final sign = value > 0 ? '+' : '';
    final absolute = value.abs();
    final text = absolute == absolute.roundToDouble()
        ? absolute.round().toString()
        : absolute.toStringAsFixed(1).replaceAll('.', ',');
    return '$sign${value < 0 ? '-' : ''}$text%';
  }

  /// `15.05.2026` in Europe/Istanbul.
  ///
  /// Date-only API values (`YYYY-MM-DD`, e.g. `birth_date`, `next_billing_date`)
  /// are calendar dates, not instants; formatting them directly avoids a
  /// timezone shift on devices outside UTC+3.
  static String date(String? iso) {
    if (iso != null && RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(iso)) {
      final parts = iso.split('-');
      return '${parts[2]}.${parts[1]}.${parts[0]}';
    }
    final value = parseDateTime(iso);
    if (value == null) return '—';
    final local = toIstanbul(value);
    return '${_two(local.day)}.${_two(local.month)}.${local.year}';
  }

  /// `15.05` (day + month) for compact chart labels.
  static String dayMonth(String? iso) {
    final formatted = date(iso);
    return formatted.length >= 5 ? formatted.substring(0, 5) : formatted;
  }

  /// `15.05.2026 14:30` in Europe/Istanbul.
  static String dateTime(String? iso) {
    final value = parseDateTime(iso);
    if (value == null) return '—';
    final local = toIstanbul(value);
    return '${_two(local.day)}.${_two(local.month)}.${local.year} '
        '${_two(local.hour)}:${_two(local.minute)}';
  }

  /// `14:30` in Europe/Istanbul.
  static String time(String? iso) {
    final value = parseDateTime(iso);
    if (value == null) return '—';
    final local = toIstanbul(value);
    return '${_two(local.hour)}:${_two(local.minute)}';
  }

  static String monthYear(DateTime value) =>
      '${_months[value.month - 1]} ${value.year}';

  static String monthShort(DateTime value) => _months[value.month - 1];

  static String weekday(DateTime value) => _weekdays[value.weekday - 1];

  static String relativeDay(String? iso) {
    final value = parseDateTime(iso);
    if (value == null) return '—';
    final local = toIstanbul(value);
    final now = toIstanbul(DateTime.now().toUtc());
    final day = DateTime(local.year, local.month, local.day);
    final today = DateTime(now.year, now.month, now.day);
    final diff = today.difference(day).inDays;
    if (diff == 0) return 'Bugün';
    if (diff == 1) return 'Dün';
    if (diff > 1 && diff < 7) return '$diff gün önce';
    return date(iso);
  }

  /// Parses API timestamps. Date-only values (`2026-05-15`) are treated as
  /// local calendar dates; full timestamps keep their timezone.
  static DateTime? parseDateTime(String? iso) {
    if (iso == null || iso.isEmpty) return null;
    if (RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(iso)) {
      final parts = iso.split('-');
      final year = int.tryParse(parts[0]);
      final month = int.tryParse(parts[1]);
      final day = int.tryParse(parts[2]);
      if (year == null || month == null || day == null) return null;
      return DateTime(year, month, day);
    }
    return DateTime.tryParse(iso);
  }

  /// Europe/Istanbul is a fixed UTC+3 offset (no DST since 2016).
  static DateTime toIstanbul(DateTime value) {
    final utc = value.isUtc ? value : value.toUtc();
    return utc.add(const Duration(hours: 3));
  }

  /// Converts a local Istanbul date to an ISO-8601 UTC timestamp for the API.
  static String toApiTimestamp(DateTime localIstanbul) {
    final utc = DateTime.utc(
      localIstanbul.year,
      localIstanbul.month,
      localIstanbul.day,
      localIstanbul.hour,
      localIstanbul.minute,
      localIstanbul.second,
    ).subtract(const Duration(hours: 3));
    return utc.toIso8601String();
  }

  /// ISO date (`2026-05-15`) for date-only API fields.
  static String toApiDate(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-'
      '${_two(value.month)}-${_two(value.day)}';

  static DateTime nowIstanbul() => toIstanbul(DateTime.now().toUtc());

  /// Turkish-aware uppercase for stamps/labels.
  static String trUpper(String value) =>
      value.replaceAll('i', 'İ').replaceAll('ı', 'I').toUpperCase();

  /// Turkish-aware lowercase for category name matching.
  static String trLower(String value) =>
      value.replaceAll('İ', 'i').replaceAll('I', 'ı').toLowerCase();

  static String _two(int value) => value.toString().padLeft(2, '0');

  static String _group(String digits) {
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      final remaining = digits.length - i;
      buffer.write(digits[i]);
      if (remaining > 1 && remaining % 3 == 1) buffer.write('.');
    }
    return buffer.toString();
  }
}

/// Keyboard formatter that keeps only digits, one comma and at most two
/// decimals.
class MoneyInputFormatter {
  MoneyInputFormatter._();

  static String sanitize(String value) {
    // Keep digits, dots (thousands) and at most one comma (decimals).
    var text = value.replaceAll(RegExp(r'[^0-9.,]'), '');
    final firstComma = text.indexOf(',');
    if (firstComma != -1) {
      final whole = text.substring(0, firstComma);
      final rawFraction = text.substring(firstComma + 1).replaceAll(',', '');
      final fraction = rawFraction.length > 2
          ? rawFraction.substring(0, 2)
          : rawFraction;
      text = '$whole,$fraction';
    }
    return text;
  }
}
