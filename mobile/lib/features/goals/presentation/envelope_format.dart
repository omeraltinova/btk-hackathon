import 'package:cuzdan_kocu/core/format/money.dart';
import 'package:cuzdan_kocu/core/models/finance_models.dart';

// Display rules for the Zarflar tab, mirrored from
// frontend/components/EnvelopeBudgetClient.tsx. Money stays in kuruş (Money.fromApi).

/// Open zarflar only (budget above zero), in web order: over, watch, savings
/// goal, then the rest. Equal priorities keep the API order.
List<TransactionBudgetEnvelope> visibleEnvelopes(List<TransactionBudgetEnvelope> envelopes) {
  final open = <TransactionBudgetEnvelope>[
    for (final envelope in envelopes)
      if (Money.fromApi(envelope.budget) > 0) envelope,
  ];
  final order = <int>[for (var index = 0; index < open.length; index++) index];
  order.sort((first, second) {
    final byPriority = _priority(open[first]).compareTo(_priority(open[second]));
    return byPriority != 0 ? byPriority : first.compareTo(second);
  });
  return <TransactionBudgetEnvelope>[for (final index in order) open[index]];
}

int _priority(TransactionBudgetEnvelope envelope) {
  if (envelope.status == 'over') return 0;
  if (envelope.status == 'watch') return 1;
  if (envelope.isSavingsGoal) return 2;
  return 3;
}

/// The zarf name without the " zarfı" suffix that the API adds to every label (web
/// `baseEnvelopeName`).
String baseEnvelopeName(TransactionBudgetEnvelope envelope) {
  const suffix = ' zarfı';
  final label = envelope.label;
  return label.endsWith(suffix) ? label.substring(0, label.length - suffix.length) : label;
}

/// Distinct base names of the given zarflar, in order, for the name field's suggestions.
List<String> envelopeNameSuggestions(List<TransactionBudgetEnvelope> envelopes) {
  final names = <String>{for (final envelope in envelopes) baseEnvelopeName(envelope)};
  return names.toList(growable: false);
}

/// The selected zarf when it is visible, otherwise the first one (the web default).
TransactionBudgetEnvelope? selectedEnvelopeFor(
  List<TransactionBudgetEnvelope> visible,
  String? slug,
) {
  if (slug != null) {
    for (final envelope in visible) {
      if (envelope.slug == slug) return envelope;
    }
  }
  return visible.isEmpty ? null : visible.first;
}

/// The zarf whose category name matches, compared like `toLocaleLowerCase('tr-TR')`.
TransactionBudgetEnvelope? envelopeForCategoryName(
  List<TransactionBudgetEnvelope> envelopes,
  String categoryName,
) {
  final key = trLowerKey(categoryName);
  for (final envelope in envelopes) {
    if (trLowerKey(envelope.categoryName) == key) return envelope;
  }
  return null;
}

/// Lowercases with Turkish i rules (`I` to `ı`, `İ` to `i`) before the default lowercase.
String trLowerKey(String value) => value.replaceAll('I', 'ı').replaceAll('İ', 'i').toLowerCase();

/// Status pill text. A savings goal reads "Birikim"; other zarflar show their status.
String envelopeStatusLabel(TransactionBudgetEnvelope envelope) {
  if (envelope.isSavingsGoal) return 'Birikim';
  return switch (envelope.status) {
    'over' => 'Aşıldı',
    'watch' => 'Dikkat',
    _ => 'Rahat',
  };
}

/// "%42,5 kullanıldı", or "Limit yok" when there is no limit to compare with.
String envelopeUsedPercentText(String? usedPercent) {
  final value = usedPercent == null
      ? null
      : double.tryParse(usedPercent.trim().replaceAll(',', '.'));
  if (value == null || !value.isFinite) return 'Limit yok';
  return '%${_formatTrNumber(value)} kullanıldı';
}

/// Share of the limit already spent, clamped to 0..1 for the progress bar.
double envelopeProgressRatio(TransactionBudgetEnvelope envelope) {
  final budget = Money.fromApi(envelope.budget);
  if (budget <= 0) return 0;
  final ratio = Money.fromApi(envelope.spent) / budget;
  if (ratio < 0) return 0;
  if (ratio > 1) return 1;
  return ratio;
}

/// Sum of the daily safe amounts of spending zarflar. Savings goals are left out:
/// their daily figure is a saving target, not spending room.
int envelopeSafeDailyKurus(List<TransactionBudgetEnvelope> envelopes) {
  var total = 0;
  for (final envelope in envelopes) {
    if (!envelope.isSavingsGoal) {
      total += Money.fromApi(envelope.safeDailyAmount);
    }
  }
  return total;
}

/// Note shown under the selected zarf, by its state.
String envelopeDetailNote(TransactionBudgetEnvelope envelope) {
  if (envelope.isSavingsGoal) {
    return 'Bu zarf harcama uyarısı değil; ay içindeki birikim hedefini görünür tutar.';
  }
  return switch (envelope.status) {
    'over' =>
      'Bu zarf aylık sınırı geçti. Yeni gider eklemeden önce son kayıtları kontrol etmek iyi olur.',
    'watch' =>
      'Bu zarf sınıra yaklaştı. Ay sonuna kadar güvenli günlük tutarı referans alabilirsin.',
    _ => 'Bu zarf şu an rahat görünüyor. Kalan tutar ay sonuna kadar kullanılabilir.',
  };
}

/// Parses a typed zarf amount such as `1.250,50`. Text without a digit (a lone comma)
/// is rejected; plain parsing would read it as 0 and close the zarf by accident.
int? parseEnvelopeAmount(String raw) {
  if (!RegExp(r'\d').hasMatch(raw)) return null;
  return Money.parseInput(raw);
}

/// Text for the limit field: `2500.00` becomes `2500,00` (the web's amountInput).
String budgetInputText(String apiAmount) => apiAmount.replaceFirst('.', ',');

/// Turkish number with at most one decimal and `.` thousands separators, e.g. `1.250,5`.
String _formatTrNumber(double value) {
  final tenths = (value.abs() * 10).round();
  final whole = (tenths ~/ 10).toString();
  final grouped = StringBuffer();
  for (var index = 0; index < whole.length; index++) {
    if (index > 0 && (whole.length - index) % 3 == 0) {
      grouped.write('.');
    }
    grouped.write(whole[index]);
  }
  final fraction = tenths % 10;
  final text = fraction == 0 ? grouped.toString() : '$grouped,$fraction';
  return value < 0 && tenths != 0 ? '-$text' : text;
}
