/// Money text-field helpers — port of `frontend/lib/money-input.ts`.
///
/// Backend transports dot-decimal strings; the UI shows Turkish comma
/// decimals. All validation happens on the normalized dot-decimal form.
library;

/// Converts a backend dot-decimal string for display: `1250.50` → `1250,50`.
String amountInput(String? amount) => (amount ?? '').replaceAll('.', ',');

/// Normalizes user input (`1.250,50` / `1250,50` / `1250.50`) to the
/// dot-decimal payload string `1250.50`.
String normalizeAmountInput(String raw) {
  var value = raw.trim();
  if (value.contains(',')) {
    // Turkish style: strip thousand dots, comma becomes the decimal point.
    value = value.replaceAll('.', '').replaceAll(',', '.');
  }
  return value;
}

/// True when the normalized input is a valid amount (`^\d+(\.\d{1,2})?$`).
bool isValidAmount(String raw) {
  final normalized = normalizeAmountInput(raw);
  return RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(normalized);
}
