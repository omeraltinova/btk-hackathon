/// Integer kurus money arithmetic and Turkish currency formatting.
/// Matches master plan İK-2: never store/accumulate UI amounts as floats.
library;

/// Parses a backend decimal string (e.g. "1250.5", "-40.25", "100") or Turkish
/// formatted amount (e.g. "1.250,50", "-42,75") into integer kuruş using exact
/// string digit parsing (no IEEE 754 float drift).
int amountToKurus(Object? raw) {
  if (raw == null) return 0;
  final text = raw.toString().trim().replaceAll('₺', '').replaceAll(' ', '');
  if (text.isEmpty) return 0;

  final negative = text.startsWith('-');
  var unsigned = (negative || text.startsWith('+')) ? text.substring(1) : text;
  if (unsigned.isEmpty) return 0;
  if (unsigned.contains(',')) {
    unsigned = unsigned.replaceAll('.', '').replaceAll(',', '.');
  }

  final parts = unsigned.split('.');
  if (parts.length > 2) return 0;

  final wholeStr = parts[0].isEmpty ? '0' : parts[0];
  final whole = int.tryParse(wholeStr);
  if (whole == null) return 0;

  var frac = 0;
  if (parts.length == 2) {
    final fracRaw = parts[1];
    if (fracRaw.isNotEmpty) {
      if (!RegExp(r'^\d+$').hasMatch(fracRaw)) return 0;
      if (fracRaw.length == 1) {
        frac = int.parse(fracRaw) * 10;
      } else if (fracRaw.length == 2) {
        frac = int.parse(fracRaw);
      } else {
        // Round half-up cleanly to 2 decimal places
        final base = int.parse(fracRaw.substring(0, 2));
        final thirdDigit = int.parse(fracRaw[2]);
        frac = base + (thirdDigit >= 5 ? 1 : 0);
      }
    }
  }

  final total = whole * 100 + frac;
  return negative ? -total : total;
}

/// Formats integer kuruş into Turkish currency string: `1.250,50 ₺` or `-1.250,50 ₺`.
String formatKurus(int kurus) {
  final negative = kurus < 0;
  final abs = kurus.abs();
  final whole = abs ~/ 100;
  final frac = abs % 100;

  final wholeFormatted = _formatWithDots(whole);
  final fracFormatted = frac.toString().padLeft(2, '0');
  final sign = negative ? '-' : '';
  return '$sign$wholeFormatted,$fracFormatted ₺';
}

String _formatWithDots(int whole) {
  final str = whole.toString();
  if (str.length <= 3) return str;
  final buf = StringBuffer();
  var count = 0;
  for (var i = str.length - 1; i >= 0; i--) {
    buf.write(str[i]);
    count++;
    if (count == 3 && i != 0) {
      buf.write('.');
      count = 0;
    }
  }
  return buf.toString().split('').reversed.join();
}

/// Converts backend decimal string (`1250.50`) into Turkish input text (`1250,50`).
String amountInput(String value) {
  return value.replaceAll('.', ',');
}

/// Normalizes Turkish decimal input (`1.250,50` -> `1250.50`) for API submission.
String normalizeAmountInput(String value) {
  final cleaned = value.trim().replaceAll('₺', '').replaceAll(' ', '');
  if (cleaned.contains(',')) {
    return cleaned.replaceAll('.', '').replaceAll(',', '.');
  }
  return cleaned;
}

/// Validates either normalized API amount (`1250.50`) or Turkish input (`250,00`), strictly > 0.
bool isValidPositiveAmount(String input) {
  final normalized = normalizeAmountInput(input);
  if (!RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(normalized)) return false;
  return amountToKurus(normalized) > 0;
}

/// Formats a percentage value for Turkish display: `%18,5` or `%25`.
String formatPercentTR(Object? raw, {int maxDecimals = 1}) {
  final cleaned = (raw ?? '0').toString().trim().replaceAll(',', '.');
  final parsed = double.tryParse(cleaned);
  if (parsed == null || !parsed.isFinite) return '%0';
  final fixed = parsed.toStringAsFixed(maxDecimals);
  final trimmed = maxDecimals > 0
      ? fixed.replaceFirst(RegExp(r'\.?0+$'), '')
      : fixed;
  return '%${trimmed.replaceAll('.', ',')}';
}

/// Formats decimal string (`"1800.00"` or numeric value) for display without trailing unit if desired.
String formatDecimalAsTL(Object? raw) => formatKurus(amountToKurus(raw));
