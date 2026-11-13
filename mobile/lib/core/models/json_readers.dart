/// Loose JSON accessors. The API is the source of truth; these helpers keep a
/// missing or unexpectedly typed field from crashing a screen.
typedef JsonMap = Map<String, dynamic>;

String readString(JsonMap json, String key, [String fallback = '']) {
  final value = json[key];
  if (value == null) return fallback;
  return value is String ? value : value.toString();
}

String? readStringOrNull(JsonMap json, String key) {
  final value = json[key];
  if (value == null) return null;
  return value is String ? value : value.toString();
}

/// Decimal fields arrive as strings (`"1250.50"`); numbers are accepted too.
String readDecimal(JsonMap json, String key, [String fallback = '0.00']) {
  final value = json[key];
  if (value is String && value.trim().isNotEmpty) return value.trim();
  if (value is num) return value.toString();
  return fallback;
}

String? readDecimalOrNull(JsonMap json, String key) {
  final value = json[key];
  if (value is String && value.trim().isNotEmpty) return value.trim();
  if (value is num) return value.toString();
  return null;
}

int readInt(JsonMap json, String key, [int fallback = 0]) => readIntOrNull(json, key) ?? fallback;

int? readIntOrNull(JsonMap json, String key) {
  final value = json[key];
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value.trim());
  return null;
}

double readDouble(JsonMap json, String key, [double fallback = 0]) =>
    readDoubleOrNull(json, key) ?? fallback;

double? readDoubleOrNull(JsonMap json, String key) {
  final value = json[key];
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value.trim());
  return null;
}

bool readBool(JsonMap json, String key, [bool fallback = false]) {
  final value = json[key];
  return value is bool ? value : fallback;
}

DateTime? readDateTimeOrNull(JsonMap json, String key) {
  final value = json[key];
  if (value is! String || value.trim().isEmpty) return null;
  return DateTime.tryParse(value.trim());
}

DateTime readDateTime(JsonMap json, String key) =>
    readDateTimeOrNull(json, key) ?? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);

JsonMap readJsonMap(JsonMap json, String key) {
  final value = json[key];
  return value is Map<String, dynamic> ? value : const <String, dynamic>{};
}

JsonMap? readJsonMapOrNull(JsonMap json, String key) {
  final value = json[key];
  return value is Map<String, dynamic> ? value : null;
}

List<JsonMap> readJsonList(JsonMap json, String key) {
  final value = json[key];
  if (value is! List<dynamic>) return const <JsonMap>[];
  return value.whereType<Map<String, dynamic>>().toList(growable: false);
}

List<String> readStringList(JsonMap json, String key) {
  final value = json[key];
  if (value is! List<dynamic>) return const <String>[];
  return value.whereType<Object>().map((item) => item.toString()).toList(growable: false);
}
