/// Converts an API decimal string (`1250.50`) to Turkish editable input (`1250,50`).
String amountInput(String value) => value.replaceAll('.', ',');

/// Strips Turkish thousands separators (`.`) and converts `,` to `.` for API submission.
String normalizeAmountInput(String value) =>
    value.trim().replaceAll('.', '').replaceAll(',', '.');

/// Validates a normalized non-negative decimal string with up to 2 decimal places.
bool isValidAmount(String value) =>
    RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(value);
