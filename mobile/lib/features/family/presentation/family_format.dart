import 'package:flutter/material.dart';

import 'package:cuzdan_kocu/core/format/date_format.dart';
import 'package:cuzdan_kocu/core/format/money.dart';
import 'package:cuzdan_kocu/core/models/family_models.dart';
import 'package:cuzdan_kocu/core/theme/app_palette.dart';

/// Koç dili options, in the order the web `<select>` lists them.
const Map<String, String> financeLevelLabels = <String, String>{
  'child': 'Çocuk koç dili',
  'beginner': 'Başlangıç',
  'intermediate': 'Orta',
  'advanced': 'İleri',
};

String financeLevelLabel(String level) => financeLevelLabels[level] ?? 'Başlangıç';

/// `18 yaş altı` or `Yetişkin`. Null for a missing or unknown status.
String? ageStatusLabel(String? status) => switch (status) {
  'minor' => '18 yaş altı',
  'adult' => 'Yetişkin',
  _ => null,
};

/// `34 yaş / Yetişkin`, or `Doğum tarihi yok` when there is no birth date.
String memberAgeText(int? age, String? ageStatus) {
  if (age == null) return 'Doğum tarihi yok';
  final status = ageStatusLabel(ageStatus) ?? 'Statü hesaplanıyor';
  return '$age yaş / $status';
}

/// Overview card subtitle, e.g. `34 yaş / Yetişkin / 12 işlem`. Unknown parts are skipped.
String overviewSubtitle(FamilyMemberFinance member) {
  final age = member.age == null ? '' : '${member.age} yaş / ';
  final status = ageStatusLabel(member.ageStatus);
  final statusPart = status == null ? '' : '$status / ';
  return '$age$statusPart${member.transactionCount} işlem';
}

/// `%33,3`: the web's `Intl` rendering of a share with at most one decimal place.
String formatExpenseShare(String raw) {
  final value = double.tryParse(raw.trim().replaceAll(',', '.'));
  if (value == null || !value.isFinite) return '%0';
  final fixed = value.toStringAsFixed(1);
  final shown = fixed.endsWith('.0') ? fixed.substring(0, fixed.length - 2) : fixed;
  final text = shown.replaceAll('.', ',');
  return '%$text';
}

/// `12.05.2026 / Migros / -450,00 ₺`, or `Bu ay hareket yok` when nothing moved this month.
String latestTransactionText(FamilyMemberFinance member) {
  final at = member.latestTransactionAt;
  if (at == null) return 'Bu ay hareket yok';
  final merchant = member.latestTransactionMerchant ?? 'Son işlem';
  final amount = _latestAmount(member);
  final amountPart = amount.isEmpty ? '' : ' / $amount';
  return '${formatDate(at)} / $merchant$amountPart';
}

/// Series colours: the palette's primary and accent first, then four fixed hues converted
/// from the web's OKLCH values. Charts cycle through them by index.
Color familyChartColor(AppPalette palette, int index) {
  const hues = <Color>[Color(0xFF299F9C), Color(0xFFD87972), Color(0xFF9A73B8), Color(0xFFB56124)];
  final colors = <Color>[palette.primary, palette.accent, ...hues];
  return colors[index % colors.length];
}

String _latestAmount(FamilyMemberFinance member) {
  final raw = member.latestTransactionAmount;
  final type = member.latestTransactionType;
  if (raw == null || type == null) return '';
  final kurus = Money.fromApi(raw);
  return Money.formatKurus(type == 'expense' ? -kurus : kurus);
}
