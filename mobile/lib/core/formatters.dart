// Turkish money, date, category-scoping, and recurring-analysis helpers.
//
// Invariants enforced here:
// - Money arithmetic uses exact integer kuruş (`int`, 64-bit in Dart), never
//   binary floating-point addition/subtraction (İK-2).
// - Money renders as `1.250,50 ₺` or `-450,00 ₺` (Master Plan §6).
// - Dates render in `Europe/Istanbul` (UTC+3) as `gg.aa.yyyy` and 24-hour
//   `ss:dd` (İK-3, Master Plan §6).

import '../models/models.dart';

const Duration kIstanbulOffset = Duration(hours: 3);

const List<String> _turkishMonths = <String>[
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

const List<String> _turkishWeekdays = <String>[
  'Pazartesi',
  'Salı',
  'Çarşamba',
  'Perşembe',
  'Cuma',
  'Cumartesi',
  'Pazar',
];

const Set<String> _incomeCategoryNames = <String>{
  'maaş',
  'harçlık',
  'staj',
  'hediye',
  'freelance',
  'faiz geliri',
  'diğer gelir',
};

const Set<String> _expenseCategoryNames = <String>{
  'market',
  'fatura',
  'ulaşım',
  'kira',
  'eğitim',
  'sağlık',
  'eğlence',
  'giyim',
  'yemek',
  'akaryakıt',
  'telekom',
  'ev',
  'bakım',
  'birikim',
  'diğer',
};

/// Case-folds Turkish characters accurately (`İ` -> `i`, `I` -> `ı`).
String toTurkishLower(String input) {
  return input
      .trim()
      .replaceAll('İ', 'i')
      .replaceAll('I', 'ı')
      .replaceAll('Ğ', 'ğ')
      .replaceAll('Ü', 'ü')
      .replaceAll('Ş', 'ş')
      .replaceAll('Ö', 'ö')
      .replaceAll('Ç', 'ç')
      .toLowerCase();
}

/// Converts a backend decimal string (e.g. `"1250.50"`, `"-450.00"`, `"1250,5"`)
/// into exact integer kuruş (`125050`, `-45000`).
int amountToKurus(String? rawAmount) {
  if (rawAmount == null) return 0;
  var trimmed = rawAmount.trim();
  if (trimmed.isEmpty) return 0;

  var sign = 1;
  if (trimmed.startsWith('-')) {
    sign = -1;
    trimmed = trimmed.substring(1).trim();
  } else if (trimmed.startsWith('+')) {
    trimmed = trimmed.substring(1).trim();
  }

  // Strip currency noise if present.
  trimmed = trimmed.replaceAll('₺', '').replaceAll('TL', '').trim();

  String normalized;
  if (trimmed.contains(',')) {
    normalized = trimmed.replaceAll('.', '').replaceAll(',', '.');
  } else {
    normalized = trimmed;
  }

  final parts = normalized.split('.');
  final wholeStr = parts.isNotEmpty && parts[0].isNotEmpty ? parts[0] : '0';
  final fracRaw = parts.length > 1 ? parts[1] : '';
  final fracPadded = fracRaw.padRight(2, '0');
  final fracTwo = fracPadded.length > 2
      ? fracPadded.substring(0, 2)
      : fracPadded;

  final lira = int.tryParse(wholeStr) ?? 0;
  final kurus = int.tryParse(fracTwo) ?? 0;
  return sign * (lira * 100 + kurus);
}

int transactionAmountToKurus(String amount, TransactionType type) {
  final value = amountToKurus(amount).abs();
  return type == TransactionType.income ? value : -value;
}

String _formatThousandsDot(int nonNegativeValue) {
  final digits = nonNegativeValue.toString();
  if (digits.length <= 3) return digits;
  final buffer = StringBuffer();
  final firstGroupLen = digits.length % 3;
  if (firstGroupLen > 0) {
    buffer.write(digits.substring(0, firstGroupLen));
  }
  for (var i = firstGroupLen; i < digits.length; i += 3) {
    if (buffer.isNotEmpty) buffer.write('.');
    buffer.write(digits.substring(i, i + 3));
  }
  return buffer.toString();
}

/// Formats integer kuruş into `1.250,50 ₺` or `-450,00 ₺`.
String formatKurus(int kurusValue) {
  final sign = kurusValue < 0 ? '-' : '';
  final absolute = kurusValue.abs();
  final lira = absolute ~/ 100;
  final kurus = (absolute % 100).toString().padLeft(2, '0');
  return '$sign${_formatThousandsDot(lira)},$kurus ₺';
}

String formatAmountString(String? rawAmount) {
  return formatKurus(amountToKurus(rawAmount));
}

String formatTransactionAmount(String amount, TransactionType type) {
  return formatKurus(transactionAmountToKurus(amount, type));
}

/// Converts backend dot-decimal string `"1250.50"` to editable Turkish `"1250,50"`.
String amountToEditableInput(String raw) {
  return raw.trim().replaceAll('.', ',');
}

/// Normalizes user-entered Turkish amount `"1.250,50"` or `"1250,50"` to `"1250.50"`.
String normalizeAmountInput(String input) {
  final cleaned = input.trim().replaceAll('₺', '').replaceAll(' ', '');
  if (cleaned.contains(',')) {
    return cleaned.replaceAll('.', '').replaceAll(',', '.');
  }
  return cleaned;
}

final RegExp _validAmountPattern = RegExp(r'^\d+(\.\d{1,2})?$');

bool isValidNormalizedAmount(String normalized) {
  return _validAmountPattern.hasMatch(normalized);
}

/// Formats signed percentage delta (`+12,5%`, `-8%`) or `'Karşılaştırma yok'`.
String formatSignedPercentTR(String? value) {
  if (value == null || value.trim().isEmpty) return 'Karşılaştırma yok';
  final numeric = double.tryParse(value.trim().replaceAll(',', '.'));
  if (numeric == null || !numeric.isFinite) return 'Karşılaştırma yok';
  final sign = numeric > 0 ? '+' : '';
  return '$sign${_formatDecimalOneTR(numeric)}%';
}

/// Formats plain Turkish percent (`%32,5`).
String formatPlainPercentTR(String? value) {
  if (value == null || value.trim().isEmpty) return '%0';
  final numeric = double.tryParse(value.trim().replaceAll(',', '.'));
  if (numeric == null || !numeric.isFinite) return '%$value';
  return '%${_formatDecimalOneTR(numeric)}';
}

String _formatDecimalOneTR(double value) {
  final rounded = (value * 10).round() / 10.0;
  if ((rounded - rounded.roundToDouble()).abs() < 0.001) {
    return rounded.round().toString();
  }
  return rounded.toStringAsFixed(1).replaceAll('.', ',');
}

/// Converts any timestamp or ISO date string into `Europe/Istanbul` (UTC+3).
DateTime? tryParseIstanbul(String? raw) {
  if (raw == null || raw.trim().isEmpty) return null;
  final trimmed = raw.trim();
  // Date-only `YYYY-MM-DD`: keep calendar day directly in Istanbul time.
  final dateOnlyMatch = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$')
      .firstMatch(trimmed);
  if (dateOnlyMatch != null) {
    return DateTime.utc(
      int.parse(dateOnlyMatch.group(1)!),
      int.parse(dateOnlyMatch.group(2)!),
      int.parse(dateOnlyMatch.group(3)!),
      12,
    );
  }
  final parsed = DateTime.tryParse(trimmed);
  if (parsed == null) return null;
  final utc = parsed.isUtc ? parsed : parsed.toUtc();
  return utc.add(kIstanbulOffset);
}

DateTime nowInIstanbul() {
  return DateTime.now().toUtc().add(kIstanbulOffset);
}

String _two(int n) => n.toString().padLeft(2, '0');

/// Formats ISO date/timestamp as `gg.aa.yyyy` in `Europe/Istanbul`.
String formatDateTR(String? raw) {
  final dt = tryParseIstanbul(raw);
  if (dt == null) return raw ?? '';
  return '${_two(dt.day)}.${_two(dt.month)}.${dt.year}';
}

/// Formats ISO timestamp as `gg.aa.yyyy ss:dd` in `Europe/Istanbul`.
String formatDateTimeTR(String? raw) {
  final dt = tryParseIstanbul(raw);
  if (dt == null) return raw ?? '';
  return '${_two(dt.day)}.${_two(dt.month)}.${dt.year} ${_two(dt.hour)}:${_two(dt.minute)}';
}

/// Formats DateTime as `gg.aa.yyyy`.
String formatDateObjectTR(DateTime dt) {
  return '${_two(dt.day)}.${_two(dt.month)}.${dt.year}';
}

/// Formats DateTime as `gg.aa.yyyy ss:dd`.
String formatDateTimeObjectTR(DateTime dt) {
  return '${_two(dt.day)}.${_two(dt.month)}.${dt.year} ${_two(dt.hour)}:${_two(dt.minute)}';
}

/// Formats DateTime as `YYYY-MM-DD` for backend date fields.
String toApiDateString(DateTime dt) {
  return '${dt.year.toString().padLeft(4, '0')}-${_two(dt.month)}-${_two(dt.day)}';
}

/// Formats period start timestamp into `"Mayıs 2026"` in `Europe/Istanbul`.
String formatMonthYearTR(String? raw) {
  final dt = tryParseIstanbul(raw);
  if (dt == null) return '';
  return '${_turkishMonths[dt.month - 1]} ${dt.year}';
}

/// Formats `"YYYY-MM"` month key into `"Mayıs 2026"`.
String formatMonthKeyTR(String monthKey) {
  final parts = monthKey.split('-');
  final year = parts.isNotEmpty ? (int.tryParse(parts[0]) ?? 2026) : 2026;
  final month = parts.length > 1 ? (int.tryParse(parts[1]) ?? 1) : 1;
  final safeMonth = month.clamp(1, 12);
  return '${_turkishMonths[safeMonth - 1]} $year';
}

/// Returns `"YYYY-MM-DD"` key in `Europe/Istanbul` timezone.
String istanbulDateKey(String isoTimestamp) {
  final dt = tryParseIstanbul(isoTimestamp);
  if (dt == null) return '0000-01-01';
  return toApiDateString(dt);
}

bool isCurrentIstanbulMonth(String isoTimestamp) {
  final dt = tryParseIstanbul(isoTimestamp);
  if (dt == null) return false;
  final now = nowInIstanbul();
  return dt.year == now.year && dt.month == now.month;
}

/// Calculates next Monday label in Turkish (used in Account weekly digest card).
String nextMondayLabelTR([DateTime? reference]) {
  final today = reference ?? nowInIstanbul();
  final daysUntilMonday = today.weekday == DateTime.monday
      ? 7
      : (DateTime.daysPerWeek + 1 - today.weekday) % 7;
  final next = today.add(
    Duration(days: daysUntilMonday == 0 ? 7 : daysUntilMonday),
  );
  final weekdayName = _turkishWeekdays[next.weekday - 1];
  final monthName = _turkishMonths[next.month - 1];
  return '${_two(next.day)} $monthName $weekdayName';
}

/// Calculates client-side age from `YYYY-MM-DD` birth date.
int? calculateAgeFromBirthDate(String? birthDate) {
  if (birthDate == null || birthDate.trim().isEmpty) return null;
  final parts = birthDate.trim().split('-');
  if (parts.length != 3) return null;
  final year = int.tryParse(parts[0]);
  final month = int.tryParse(parts[1]);
  final day = int.tryParse(parts[2]);
  if (year == null || month == null || day == null) return null;

  final today = nowInIstanbul();
  var age = today.year - year;
  final hadBirthday =
      today.month > month || (today.month == month && today.day >= day);
  if (!hadBirthday) age -= 1;
  return age < 0 ? 0 : age;
}

FinanceLevel suggestedChildFinanceLevel(String birthDate) {
  final age = calculateAgeFromBirthDate(birthDate);
  return age != null && age < 18 ? FinanceLevel.child : FinanceLevel.beginner;
}

/// ISO week string (`"2026-W20"`) matching `WeeklyQuizCard.tsx`.
String isoWeekId([DateTime? date]) {
  final source = date ?? nowInIstanbul();
  final target = DateTime.utc(source.year, source.month, source.day);
  final dayNumber = target.weekday - 1; // Monday = 0 .. Sunday = 6
  final thursday = target.add(Duration(days: 3 - dayNumber));
  final firstThursday = DateTime.utc(thursday.year, 1, 4);
  final firstDayNum = firstThursday.weekday - 1;
  final diffDays = thursday.difference(firstThursday).inDays;
  final weekNumber = 1 + ((diffDays - 3 + firstDayNum) / 7).round();
  return '${thursday.year}-W${_two(weekNumber)}';
}

int weekIndexFromIsoId(String weekId) {
  final match = RegExp(r'W(\d{1,2})').firstMatch(weekId);
  if (match == null) return 0;
  return int.tryParse(match.group(1)!) ?? 0;
}

// ===== Category & Zarf Type Scoping (mirrors `frontend/lib/category-groups.ts`) =====

bool _isEnvelopeManaged(Category category) => category.budgetMonthly != null;

bool _isEnvelopeOpen(Category category) {
  if (category.budgetMonthly == null) return false;
  return amountToKurus(category.budgetMonthly) > 0;
}

bool categoryMatchesType(Category category, TransactionType type) {
  final name = toTurkishLower(category.name);
  if (category.userId != null) {
    if (_isEnvelopeManaged(category) && !_isEnvelopeOpen(category)) {
      return false;
    }
    if (type == TransactionType.income) {
      return !_isEnvelopeManaged(category) &&
          !_expenseCategoryNames.contains(name);
    }
    return !_incomeCategoryNames.contains(name) ||
        _expenseCategoryNames.contains(name);
  }
  return type == TransactionType.income
      ? _incomeCategoryNames.contains(name)
      : _expenseCategoryNames.contains(name);
}

List<Category> sortCategories(Iterable<Category> categories) {
  final list = List<Category>.from(categories);
  list.sort((Category a, Category b) {
    final ownership = (a.userId != null ? 1 : 0) - (b.userId != null ? 1 : 0);
    if (ownership != 0) return ownership;
    return toTurkishLower(a.name).compareTo(toTurkishLower(b.name));
  });
  return list;
}

List<Category> categoriesForType(
  Iterable<Category> categories,
  TransactionType type,
) {
  return sortCategories(
    categories.where((Category c) => categoryMatchesType(c, type)),
  );
}

bool hasCategoryForType(
  Iterable<Category> categories,
  String categoryId,
  TransactionType type,
) {
  if (categoryId.isEmpty) return false;
  return categoriesForType(
    categories,
    type,
  ).any((Category c) => c.id == categoryId);
}

// ===== Recurring Payment History Analysis (mirrors `recurring-analysis.ts`) =====

bool isPastTransaction(TransactionItem tx) {
  final parsed = DateTime.tryParse(tx.occurredAt);
  if (parsed == null) return true;
  return !parsed.toUtc().isAfter(DateTime.now().toUtc());
}

bool isSubscriptionPaymentCandidate(TransactionItem tx, SubscriptionItem sub) {
  if (tx.subscriptionId == sub.id) return true;
  if (tx.subscriptionId != null) return false;
  if (tx.userId != sub.userId || tx.type != sub.type) return false;
  if (!isPastTransaction(tx)) return false;

  final subMerchant = toTurkishLower(sub.merchant ?? '');
  final subName = toTurkishLower(sub.name);
  final txMerchant = toTurkishLower(tx.merchant ?? '');
  final txDesc = toTurkishLower(tx.description ?? '');

  final merchantMatches =
      subMerchant.isNotEmpty &&
      txMerchant.isNotEmpty &&
      (txMerchant.contains(subMerchant) || subMerchant.contains(txMerchant));
  final nameMatches =
      subName.isNotEmpty &&
      (txMerchant.contains(subName) || txDesc.contains(subName));
  final amountMatches = amountToKurus(tx.amount) == amountToKurus(sub.amount);

  return tx.source == TransactionSource.recurring ||
      merchantMatches ||
      nameMatches ||
      amountMatches;
}

List<TransactionItem> subscriptionPaymentHistory(
  Iterable<TransactionItem> transactions,
  SubscriptionItem sub,
) {
  final matched = transactions
      .where((TransactionItem tx) => isSubscriptionPaymentCandidate(tx, sub))
      .toList();
  matched.sort((TransactionItem a, TransactionItem b) {
    final da =
        DateTime.tryParse(a.occurredAt) ??
        DateTime.fromMillisecondsSinceEpoch(0);
    final db =
        DateTime.tryParse(b.occurredAt) ??
        DateTime.fromMillisecondsSinceEpoch(0);
    return db.compareTo(da);
  });
  return matched;
}

int subscriptionPaidTotalKurus(
  Iterable<TransactionItem> transactions,
  SubscriptionItem sub,
) {
  return subscriptionPaymentHistory(transactions, sub).fold<int>(
    0,
    (int sum, TransactionItem tx) => sum + amountToKurus(tx.amount).abs(),
  );
}

int? subscriptionLatestIncreaseKurus(
  Iterable<TransactionItem> transactions,
  SubscriptionItem sub,
) {
  final history = subscriptionPaymentHistory(transactions, sub);
  if (history.length < 2) return null;
  return amountToKurus(history[0].amount).abs() -
      amountToKurus(history[1].amount).abs();
}
