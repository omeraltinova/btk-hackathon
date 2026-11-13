import 'package:intl/intl.dart';

/// Turkish money/date/percent formatting, mirroring `frontend/lib/format.ts`.
///
/// Money: `1.250,50 ₺` (dot thousands, comma decimals, ₺ after, space).
/// Dates: `gg.aa.yyyy` in Europe/Istanbul local time.
class TrFormat {
  TrFormat._();

  static final NumberFormat _group = NumberFormat.decimalPattern('tr_TR');

  /// Parse a backend decimal string ("1250.50" or "1.250,50") into kurus (int).
  static int amountToKurus(String amount) {
    final String trimmed = amount.trim();
    final int sign = trimmed.startsWith('-') ? -1 : 1;
    final String normalized = trimmed.replaceFirst('-', '').replaceAll(',', '.');
    final List<String> parts = normalized.split('.');
    // Handle "1.250,50" style inputs already normalized to "1.250.50" above:
    // the last segment is the fractional part only when the source had a comma.
    int lira;
    String fraction;
    if (parts.length > 2) {
      // Thousands-separated with dot decimal: join all but last.
      lira = int.tryParse(parts.sublist(0, parts.length - 1).join()) ?? 0;
      fraction = parts.last;
    } else if (parts.length == 2) {
      lira = int.tryParse(parts[0]) ?? 0;
      fraction = parts[1];
    } else {
      lira = int.tryParse(parts[0]) ?? 0;
      fraction = '';
    }
    final int kurus = int.tryParse(fraction.padRight(2, '0').substring(0, 2)) ?? 0;
    return sign * (lira * 100 + kurus);
  }

  static int transactionAmountToKurus(String amount, String type) {
    final int value = amountToKurus(amount);
    return type == 'income' ? value : -value;
  }

  static String _formatKurusValue(int value) {
    final String sign = value < 0 ? '-' : '';
    final int absolute = value.abs();
    final int lira = absolute ~/ 100;
    final String kurus = (absolute % 100).toString().padLeft(2, '0');
    return '$sign${_group.format(lira)},$kurus';
  }

  /// `1.250,50 ₺` from a kurus int.
  static String formatKurus(int value) => '${_formatKurusValue(value)} ₺';

  /// `1.250,50 ₺` from a backend decimal string.
  static String money(String amount) => formatKurus(amountToKurus(amount));

  /// Signed transaction display: income `+`, expense `-`.
  static String transactionAmount(String amount, String type) =>
      formatKurus(transactionAmountToKurus(amount, type));

  /// Plain `1.250,50` without the ₺ symbol (inputs, chart labels).
  static String moneyPlain(String amount) => _formatKurusValue(amountToKurus(amount));

  /// `gg.aa.yyyy` in Europe/Istanbul.
  static String date(DateTime value) {
    final DateTime ist = value.toUtc().add(const Duration(hours: 3));
    final String d = ist.day.toString().padLeft(2, '0');
    final String m = ist.month.toString().padLeft(2, '0');
    return '$d.$m.${ist.year}';
  }

  /// `gg.aa.yyyy ss:dd` in Europe/Istanbul.
  static String dateTime(DateTime value) {
    final DateTime ist = value.toUtc().add(const Duration(hours: 3));
    final String d = ist.day.toString().padLeft(2, '0');
    final String m = ist.month.toString().padLeft(2, '0');
    final String hh = ist.hour.toString().padLeft(2, '0');
    final String mm = ist.minute.toString().padLeft(2, '0');
    return '$d.$m.${ist.year} $hh:$mm';
  }

  /// Turkish month name, e.g. "Mayıs 2026".
  static String monthLabel(DateTime value) {
    const List<String> months = [
      'Ocak', 'Şubat', 'Mart', 'Nisan', 'Mayıs', 'Haziran',
      'Temmuz', 'Ağustos', 'Eylül', 'Ekim', 'Kasım', 'Aralık',
    ];
    final DateTime ist = value.toUtc().add(const Duration(hours: 3));
    return '${months[ist.month - 1]} ${ist.year}';
  }

  /// `+12,5%` / `-3%` / "Karşılaştırma yok" for null.
  static String percent(String? value) {
    if (value == null) return 'Karşılaştırma yok';
    final double numeric = double.tryParse(value.replaceAll(',', '.')) ?? 0;
    final String sign = numeric > 0 ? '+' : '';
    final NumberFormat fmt = NumberFormat.decimalPattern('tr_TR')
      ..maximumFractionDigits = 1
      ..minimumFractionDigits = 0;
    return '$sign${fmt.format(numeric)}%';
  }

  /// Raw percent for progress bars (0-100 double).
  static double percentValue(String? value) =>
      double.tryParse((value ?? '0').replaceAll(',', '.')) ?? 0;

  /// ISO date (yyyy-MM-dd) → DateTime at local noon (avoids DST edges).
  static DateTime parseDateOnly(String iso) {
    final List<String> parts = iso.split('-');
    if (parts.length < 3) return DateTime.now();
    return DateTime(
      int.parse(parts[0]),
      int.parse(parts[1]),
      int.parse(parts[2]),
      12,
    );
  }

  /// DateTime → ISO yyyy-MM-dd (for birth_date / next_billing_date fields).
  static String toIsoDateOnly(DateTime value) {
    final String m = value.month.toString().padLeft(2, '0');
    final String d = value.day.toString().padLeft(2, '0');
    return '${value.year}-$m-$d';
  }

  /// Normalize a user-typed money string ("1.250,50") to backend decimal ("1250.50").
  static String normalizeAmountInput(String value) =>
      value.replaceAll('.', '').replaceAll(',', '.');

  /// Display normalization for typed amounts: dot → comma.
  static String amountInput(String value) => value.replaceAll('.', ',');

  static bool isValidAmount(String value) =>
      RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(value);

  /// Turkish initials for avatars ("Ayşe Yılmaz" → "AY").
  static String initials(String name) {
    final List<String> parts =
        name.split(' ').where((p) => p.isNotEmpty).take(2).toList();
    return parts.map((p) => p[0].toUpperCase()).join();
  }
}
