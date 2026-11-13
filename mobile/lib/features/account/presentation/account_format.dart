import 'package:cuzdan_kocu/core/api/api_exception.dart';

/// Finance levels a user can pick. `child` is managed from the family screen.
const Map<String, String> editableFinanceLevelLabels = <String, String>{
  'beginner': 'Başlangıç',
  'intermediate': 'Orta',
  'advanced': 'İleri',
};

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

String financeLevelLabel(String level) =>
    level == 'child' ? 'Çocuk koç dili' : editableFinanceLevelLabels[level] ?? level;

/// The form starts on a real level; a child value is shown as "Başlangıç", as on the web.
String editableFinanceLevel(String level) =>
    editableFinanceLevelLabels.containsKey(level) ? level : 'beginner';

String ageStatusLabel(String status) => switch (status) {
  'minor' => '18 yaş altı',
  'adult' => 'Yetişkin',
  _ => status,
};

/// `16 yaş / 18 yaş altı`, or the web's fallback when the birth date is missing.
String ageHelperText(int? age, String? ageStatus) {
  if (age == null) return 'Yaş otomatik hesaplanır.';
  final status = ageStatus == null ? 'Statü hesaplanıyor' : ageStatusLabel(ageStatus);
  return '$age yaş / $status';
}

/// The next Monday after [wall] (an Istanbul wall-clock date), e.g. `18 Mayıs pazartesi`.
String nextMondayLabel(DateTime wall) {
  final next = DateTime.utc(wall.year, wall.month, wall.day + (8 - wall.weekday));
  return '${_two(next.day)} ${_monthNames[next.month - 1]} pazartesi';
}

/// Backend or fallback Turkish message for any failed call.
String errorMessage(Object error, String fallback) =>
    error is ApiException ? error.message : fallback;

String _two(int value) => value.toString().padLeft(2, '0');
