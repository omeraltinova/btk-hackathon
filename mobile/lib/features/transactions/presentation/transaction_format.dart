import 'package:flutter/material.dart';

import 'package:cuzdan_kocu/core/format/date_format.dart';
import 'package:cuzdan_kocu/core/models/finance_models.dart';

const Map<String, String> billingCycleLabels = <String, String>{
  'weekly': 'Haftalık',
  'monthly': 'Aylık',
  'yearly': 'Yıllık',
  'custom': 'Özel',
};

const Map<String, String> recurrenceUnitLabels = <String, String>{
  'day': 'Gün',
  'week': 'Hafta',
  'month': 'Ay',
  'year': 'Yıl',
};

/// Category text in a select. User categories carry the web's `· özel` suffix.
String categoryOptionLabel(Category category) =>
    category.userId != null ? '${category.name} · özel' : category.name;

/// Category name shown on a row, as the web does: `Kategorisiz` when unset.
String categoryLabel(String? categoryId, Map<String, String> namesById) {
  if (categoryId == null) return 'Kategorisiz';
  return namesById[categoryId] ?? 'Kategori';
}

/// `gg.aa.yyyy` for an Istanbul wall-clock value (see [pickWallDateTime]).
String wallDateLabel(DateTime wall) => formatDate(fromIstanbulWallClock(wall));

/// `gg.aa.yyyy SS:dd` for an Istanbul wall-clock value.
String wallDateTimeLabel(DateTime wall) => formatDateTime(fromIstanbulWallClock(wall));

/// Istanbul wall-clock components of an API instant, for pre-filling forms.
DateTime wallOf(DateTime instant) => toIstanbulWallClock(instant);

/// Wall-clock date from a `yyyy-MM-dd` value. Null when empty or unparseable.
DateTime? wallDateFromApi(String? raw) {
  final parsed = tryParseApi(raw);
  return parsed == null ? null : DateTime.utc(parsed.year, parsed.month, parsed.day);
}

/// Date then time pickers. Returns the chosen wall-clock value, or null if cancelled.
Future<DateTime?> pickWallDateTime(BuildContext context, DateTime wall) async {
  final date = await showDatePicker(
    context: context,
    initialDate: DateTime(wall.year, wall.month, wall.day),
    firstDate: DateTime(2000),
    lastDate: DateTime(2100),
  );
  if (date == null || !context.mounted) return null;
  final time = await showTimePicker(
    context: context,
    initialTime: TimeOfDay(hour: wall.hour, minute: wall.minute),
  );
  if (time == null) return null;
  return DateTime.utc(date.year, date.month, date.day, time.hour, time.minute);
}

/// Date-only picker for recurring rules. Returns a wall-clock date at midnight.
Future<DateTime?> pickWallDate(BuildContext context, DateTime? current) async {
  final date = await showDatePicker(
    context: context,
    initialDate: current ?? istanbulNow(),
    firstDate: DateTime(2000),
    lastDate: DateTime(2100),
  );
  return date == null ? null : DateTime.utc(date.year, date.month, date.day);
}
