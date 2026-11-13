import 'package:flutter/material.dart';

import 'package:cuzdan_kocu/core/models/misc_models.dart';
import 'package:cuzdan_kocu/core/theme/app_palette.dart';

/// Severity label copy from the web bell (`info`, `warning`, `critical`).
String insightSeverityLabel(String severity) => switch (severity) {
  'warning' => 'Dikkat',
  'critical' => 'Öncelikli',
  _ => 'Bilgi',
};

/// Severity dot colour, taken from the palette: info is ink green, warning gold, critical red.
Color insightSeverityColor(AppPalette palette, String severity) => switch (severity) {
  'warning' => palette.accent,
  'critical' => palette.destructive,
  _ => palette.primary,
};

/// Web path an insight links to (same rules as the web bell). Map it with `mobileRouteFor`.
String insightWebPath(ProactiveInsight insight) {
  final type = insight.insightType;
  if (type == 'receipt_activity' || type == 'upcoming_recurring') return '/transactions';
  if (type == 'savings_opportunity' || type.contains('goal')) return '/goals';
  return '/dashboard';
}
