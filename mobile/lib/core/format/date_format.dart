/// Europe/Istanbul is UTC+3 all year round (no DST since 2016), so a fixed offset
/// is exact. Stored instants are UTC; everything the user sees is Istanbul time.
const Duration istanbulOffset = Duration(hours: 3);

const List<String> _monthNames = <String>[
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

final RegExp _dateOnly = RegExp(r'^\d{4}-\d{2}-\d{2}$');

/// Returns Istanbul wall-clock components for an instant. The returned value is
/// flagged UTC only to avoid local-zone surprises; read its fields, not its zone.
DateTime toIstanbulWallClock(DateTime instant) => instant.toUtc().add(istanbulOffset);

/// Interprets Istanbul wall-clock components (e.g. from a date picker) as a UTC instant.
DateTime fromIstanbulWallClock(DateTime wall) => DateTime.utc(
  wall.year,
  wall.month,
  wall.day,
  wall.hour,
  wall.minute,
  wall.second,
).subtract(istanbulOffset);

/// The current Istanbul wall-clock time.
DateTime istanbulNow() => toIstanbulWallClock(DateTime.now());

/// `gg.aa.yyyy`, e.g. `15.05.2026`.
String formatDate(DateTime instant) {
  final wall = toIstanbulWallClock(instant);
  return '${_two(wall.day)}.${_two(wall.month)}.${wall.year}';
}

/// `gg.aa.yyyy SS:dd`, e.g. `15.05.2026 14:30`.
String formatDateTime(DateTime instant) => '${formatDate(instant)} ${formatTime(instant)}';

/// `SS:dd` (24 hour), e.g. `14:30`.
String formatTime(DateTime instant) {
  final wall = toIstanbulWallClock(instant);
  return '${_two(wall.hour)}:${_two(wall.minute)}';
}

/// Formats an API date or datetime string for display. Date-only values are
/// shown as-is (no timezone shift); datetimes are converted to Istanbul time.
String formatApiDate(String raw) {
  final trimmed = raw.trim();
  if (_dateOnly.hasMatch(trimmed)) {
    final parts = trimmed.split('-');
    return '${parts[2]}.${parts[1]}.${parts[0]}';
  }
  final parsed = DateTime.tryParse(trimmed);
  return parsed == null ? trimmed : formatDate(parsed);
}

/// Formats an API datetime string as `gg.aa.yyyy SS:dd` in Istanbul time.
String formatApiDateTime(String raw) {
  final parsed = DateTime.tryParse(raw.trim());
  return parsed == null ? raw : formatDateTime(parsed);
}

/// Parses an API datetime or date string. Returns null when unparseable.
DateTime? tryParseApi(String? raw) {
  if (raw == null || raw.trim().isEmpty) return null;
  return DateTime.tryParse(raw.trim());
}

/// `yyyy-MM-dd` for a calendar day expressed as Istanbul wall-clock components.
String toApiDate(DateTime wall) => '${wall.year}-${_two(wall.month)}-${_two(wall.day)}';

/// ISO-8601 UTC string for an Istanbul wall-clock datetime, ready for the API.
String toApiDateTime(DateTime wall) => fromIstanbulWallClock(wall).toIso8601String();

/// Istanbul calendar day key (`yyyy-MM-dd`) for an instant, used to group rows.
String istanbulDayKey(DateTime instant) => toApiDate(toIstanbulWallClock(instant));

/// `Mayıs 2026` for a month shown in Istanbul time (pass the first of the month).
String monthLabel(DateTime wall) => '${_monthNames[wall.month - 1]} ${wall.year}';

String _two(int value) => value.toString().padLeft(2, '0');
