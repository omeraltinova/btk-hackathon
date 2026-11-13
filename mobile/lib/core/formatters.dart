// Turkish money (integer kuruş, 1.250,50 ₺) and Europe/Istanbul (UTC+3, gg.aa.yyyy)
// formatting utilities. Never uses floating-point arithmetic for money (İK-2, İK-3, §6).

int amountToKurus(String? rawValue) {
  if (rawValue == null) return 0;
  final normalized = rawValue.trim().replaceAll(',', '.');
  if (normalized.isEmpty) return 0;
  final sign = normalized.startsWith('-') ? -1 : 1;
  final unsigned = normalized.replaceFirst(RegExp(r'^[+-]'), '');
  final parts = unsigned.split('.');
  final liraPart = parts.isNotEmpty ? parts[0] : '0';
  final kurusPart = parts.length > 1 ? parts[1] : '00';
  final liras = int.tryParse(liraPart.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
  final paddedKurus = '${kurusPart.replaceAll(RegExp(r'[^0-9]'), '')}00';
  final kurus = int.tryParse(paddedKurus.substring(0, 2)) ?? 0;
  return sign * (liras * 100 + kurus);
}

String _formatThousandsTR(int value) {
  final digits = value.abs().toString();
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) {
      buffer.write('.');
    }
    buffer.write(digits[i]);
  }
  return buffer.toString();
}

String formatKurus(int kurus) {
  final sign = kurus < 0 ? '-' : '';
  final absKurus = kurus.abs();
  final liras = absKurus ~/ 100;
  final cents = absKurus % 100;
  final formattedLiras = _formatThousandsTR(liras);
  final formattedCents = cents.toString().padLeft(2, '0');
  return '$sign$formattedLiras,$formattedCents ₺';
}

String formatMoneyTR(String? rawAmount) {
  return formatKurus(amountToKurus(rawAmount));
}

String formatSignedAmount({
  required String amount,
  required bool isExpense,
}) {
  final kurus = amountToKurus(amount).abs();
  return formatKurus(isExpense ? -kurus : kurus);
}

String kurusToDecimalString(int kurus) {
  final sign = kurus < 0 ? '-' : '';
  final absKurus = kurus.abs();
  final liras = absKurus ~/ 100;
  final cents = (absKurus % 100).toString().padLeft(2, '0');
  return '$sign$liras.$cents';
}

String normalizeMoneyInput(String value) {
  final trimmed = value.trim().replaceAll(RegExp(r'\s+'), '');
  if (trimmed.contains(',')) {
    return trimmed.replaceAll('.', '').replaceAll(',', '.');
  }
  return trimmed;
}

bool isValidPositiveMoneyInput(String value) {
  final normalized = normalizeMoneyInput(value);
  if (!RegExp(r'^\d+(?:\.\d{1,2})?$').hasMatch(normalized)) {
    return false;
  }
  return amountToKurus(normalized) > 0;
}

/// Converts any UTC or ISO timestamp to Europe/Istanbul time (UTC+3).
DateTime toIstanbulDateTime(String isoString) {
  final parsed = DateTime.tryParse(isoString);
  if (parsed == null) {
    return DateTime.now().toUtc().add(const Duration(hours: 3));
  }
  return parsed.toUtc().add(const Duration(hours: 3));
}

/// Formats an ISO timestamp or YYYY-MM-DD date string as `gg.aa.yyyy` in Europe/Istanbul.
String formatDateTR(String? rawValue) {
  if (rawValue == null || rawValue.trim().isEmpty) return '-';
  final trimmed = rawValue.trim();
  final dateOnlyMatch = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(trimmed);
  if (dateOnlyMatch != null) {
    return '${dateOnlyMatch.group(3)}.${dateOnlyMatch.group(2)}.${dateOnlyMatch.group(1)}';
  }
  final dt = toIstanbulDateTime(trimmed);
  final day = dt.day.toString().padLeft(2, '0');
  final month = dt.month.toString().padLeft(2, '0');
  final year = dt.year.toString();
  return '$day.$month.$year';
}

/// Formats an ISO timestamp as `gg.aa.yyyy SS:DD` in Europe/Istanbul.
String formatDateTimeTR(String? rawValue) {
  if (rawValue == null || rawValue.trim().isEmpty) return '-';
  final dt = toIstanbulDateTime(rawValue.trim());
  final day = dt.day.toString().padLeft(2, '0');
  final month = dt.month.toString().padLeft(2, '0');
  final year = dt.year.toString();
  final hour = dt.hour.toString().padLeft(2, '0');
  final minute = dt.minute.toString().padLeft(2, '0');
  return '$day.$month.$year $hour:$minute';
}

const List<String> _turkishMonthNames = <String>[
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

const List<String> _turkishShortMonthNames = <String>[
  'Oca',
  'Şub',
  'Mar',
  'Nis',
  'May',
  'Haz',
  'Tem',
  'Ağu',
  'Eyl',
  'Eki',
  'Kas',
  'Ara',
];

String formatMonthYearTR(DateTime date, {bool shortMonth = false}) {
  final monthIndex = (date.month - 1).clamp(0, 11);
  final monthName = shortMonth
      ? _turkishShortMonthNames[monthIndex]
      : _turkishMonthNames[monthIndex];
  return '$monthName ${date.year}';
}

String toDateInputString(DateTime date) {
  final year = date.year.toString().padLeft(4, '0');
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');
  return '$year-$month-$day';
}

String toUtcIsoFromDateAndTime(DateTime date, {int hour = 12, int minute = 0}) {
  final local = DateTime(date.year, date.month, date.day, hour, minute);
  return local.toUtc().toIso8601String();
}

int? calculateAgeFromBirthDate(String? birthDate) {
  if (birthDate == null || birthDate.trim().isEmpty) return null;
  final parsed = DateTime.tryParse(birthDate.trim());
  if (parsed == null) return null;
  final now = DateTime.now();
  var age = now.year - parsed.year;
  final hadBirthday = now.month > parsed.month ||
      (now.month == parsed.month && now.day >= parsed.day);
  if (!hadBirthday) age -= 1;
  return age < 0 ? 0 : age;
}

String getIsoWeekId(DateTime date) {
  final target = DateTime.utc(date.year, date.month, date.day);
  final dayNumber = (target.weekday + 6) % 7;
  final thursday = target.subtract(Duration(days: dayNumber - 3));
  final firstThursday = DateTime.utc(thursday.year, 1, 4);
  final weekNumber = 1 +
      ((thursday.difference(firstThursday).inDays -
                  3 +
                  ((firstThursday.weekday + 6) % 7)) /
              7)
          .round();
  return '${thursday.year}-W${weekNumber.toString().padLeft(2, '0')}';
}
