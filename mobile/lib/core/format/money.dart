/// Money helpers. Amounts are kept as integer kuruş (1/100 TL) so no floating
/// point arithmetic touches currency (İK-2). The API sends decimal strings such
/// as `"1250.50"`; users type Turkish notation such as `1.250,50`.
abstract final class Money {
  static final RegExp _currencyNoise = RegExp(r'₺|TL|TRY|[\s\u00A0]', caseSensitive: false);
  static final RegExp _digits = RegExp(r'^\d+$');
  static final RegExp _fractionDigits = RegExp(r'^\d{1,2}$');

  /// Parses an API decimal string (`"1250.5"`, `"-450.00"`) into kuruş.
  static int fromApi(String raw) {
    final trimmed = raw.trim();
    final negative = trimmed.startsWith('-');
    final unsigned = negative ? trimmed.substring(1) : trimmed;
    final parts = unsigned.split('.');
    final wholeText = parts.first.isEmpty ? '0' : parts.first;
    final whole = int.tryParse(wholeText) ?? 0;
    final fractionText = parts.length > 1 ? parts[1] : '';
    final fraction = int.tryParse(fractionText.padRight(2, '0').substring(0, 2)) ?? 0;
    final value = whole * 100 + fraction;
    return negative ? -value : value;
  }

  /// Like [fromApi] but returns null for null or blank input.
  static int? tryFromApi(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    return fromApi(raw);
  }

  /// Parses user-typed Turkish amounts: `1.250,50 ₺`, `1250,5`, `1.250`, `1250.50`.
  /// Returns null when the text is not a valid amount.
  static int? parseInput(String raw) {
    var text = raw.replaceAll(_currencyNoise, '');
    if (text.isEmpty) return null;
    var negative = false;
    if (text.startsWith('-')) {
      negative = true;
      text = text.substring(1);
    } else if (text.startsWith('+')) {
      text = text.substring(1);
    }

    String wholeText;
    var fractionText = '';
    if (text.contains(',')) {
      final separator = text.lastIndexOf(',');
      wholeText = text.substring(0, separator).replaceAll('.', '');
      fractionText = text.substring(separator + 1);
    } else if (text.contains('.')) {
      final separator = text.lastIndexOf('.');
      final tail = text.substring(separator + 1);
      final dotCount = '.'.allMatches(text).length;
      if (dotCount > 1 || tail.length == 3) {
        // Thousands separators only, e.g. `1.250` or `1.250.000`.
        wholeText = text.replaceAll('.', '');
      } else {
        wholeText = text.substring(0, separator);
        fractionText = tail;
      }
    } else {
      wholeText = text;
    }

    if (wholeText.isEmpty) wholeText = '0';
    if (!_digits.hasMatch(wholeText)) return null;
    if (fractionText.isNotEmpty && !_fractionDigits.hasMatch(fractionText)) return null;

    final lira = int.tryParse(wholeText);
    final kurus = int.tryParse(fractionText.padRight(2, '0'));
    if (lira == null || kurus == null) return null;
    final value = lira * 100 + kurus;
    return negative ? -value : value;
  }

  /// Converts kuruş back to the API decimal string, e.g. `125050` -> `1250.50`.
  static String toApi(int kurus) {
    final negative = kurus < 0;
    final absolute = kurus.abs();
    final lira = absolute ~/ 100;
    final cents = (absolute % 100).toString().padLeft(2, '0');
    return '${negative ? '-' : ''}$lira.$cents';
  }

  /// Renders kuruş as Turkish money: `1.250,50 ₺`, `-450,00 ₺`.
  static String formatKurus(int kurus, {bool signed = false}) {
    final negative = kurus < 0;
    final absolute = kurus.abs();
    final lira = absolute ~/ 100;
    final cents = (absolute % 100).toString().padLeft(2, '0');
    final prefix = negative ? '-' : (signed && kurus > 0 ? '+' : '');
    return '$prefix${_groupThousands(lira)},$cents ₺';
  }

  /// Formats an API decimal string as Turkish money.
  static String formatApi(String raw, {bool signed = false}) =>
      formatKurus(fromApi(raw), signed: signed);

  /// Formats an API percentage string (`"12.5"`) as `+12,5%`.
  /// Null means there is no comparison base.
  static String formatPercent(String? raw) {
    if (raw == null || raw.trim().isEmpty) return 'Karşılaştırma yok';
    final value = double.tryParse(raw.trim().replaceAll(',', '.'));
    if (value == null) return 'Karşılaştırma yok';
    final rounded = (value * 10).round() / 10;
    final sign = rounded > 0 ? '+' : '';
    final text = rounded == rounded.roundToDouble()
        ? rounded.toStringAsFixed(0)
        : rounded.toStringAsFixed(1).replaceAll('.', ',');
    return '$sign$text%';
  }

  static String _groupThousands(int value) {
    final digits = value.toString();
    final buffer = StringBuffer();
    for (var index = 0; index < digits.length; index++) {
      final remaining = digits.length - index;
      buffer.write(digits[index]);
      if (remaining > 1 && remaining % 3 == 1) buffer.write('.');
    }
    return buffer.toString();
  }
}
