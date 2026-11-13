import '../format/text_case.dart';
import 'json_readers.dart';

/// `parent`, `child` (family relationship) or `individual`.
/// `child` does not imply a minor: adult children keep the classic UI.
/// Use [AuthUser.isMinor] (age_status) for the kid lite-mode trigger.
class AuthUser {
  const AuthUser({
    required this.id,
    required this.email,
    required this.name,
    required this.role,
    required this.financeLevel,
    required this.isDemo,
    this.parentId,
    this.familyId,
    this.birthDate,
    this.age,
    this.ageStatus,
  });

  factory AuthUser.fromJson(JsonMap json) => AuthUser(
    id: readString(json, 'id'),
    email: readString(json, 'email'),
    name: readString(json, 'name'),
    role: readString(json, 'role', 'individual'),
    parentId: readStringOrNull(json, 'parent_id'),
    familyId: readStringOrNull(json, 'family_id'),
    birthDate: readStringOrNull(json, 'birth_date'),
    age: readIntOrNull(json, 'age'),
    ageStatus: readStringOrNull(json, 'age_status'),
    financeLevel: readString(json, 'finance_level', 'beginner'),
    isDemo: readBool(json, 'is_demo'),
  );

  final String id;
  final String email;
  final String name;
  final String role;
  final String? parentId;
  final String? familyId;
  final String? birthDate;
  final int? age;
  final String? ageStatus;
  final String financeLevel;
  final bool isDemo;

  bool get isParent => role == 'parent';
  bool get isChild => role == 'child';
  bool get isIndividual => role == 'individual';
  bool get isMinor => ageStatus == 'minor';

  String get roleLabel => switch (role) {
    'parent' => 'Ebeveyn',
    'child' => 'Çocuk',
    _ => 'Bireysel',
  };

  String get initials {
    final parts = name.trim().split(RegExp(r'\s+')).where((part) => part.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    final letters = parts.take(2).map((part) => part.substring(0, 1)).join();
    return upperTr(letters);
  }

  JsonMap toJson() => <String, dynamic>{
    'id': id,
    'email': email,
    'name': name,
    'role': role,
    'parent_id': parentId,
    'family_id': familyId,
    'birth_date': birthDate,
    'age': age,
    'age_status': ageStatus,
    'finance_level': financeLevel,
    'is_demo': isDemo,
  };
}

class TokenResponse {
  const TokenResponse({
    required this.accessToken,
    required this.expiresInDays,
    required this.user,
  });

  factory TokenResponse.fromJson(JsonMap json) => TokenResponse(
    accessToken: readString(json, 'access_token'),
    expiresInDays: readInt(json, 'expires_in_days', 7),
    user: AuthUser.fromJson(readJsonMap(json, 'user')),
  );

  final String accessToken;
  final int expiresInDays;
  final AuthUser user;
}

/// A demo (is_demo=true) account shown in the login selector.
class DemoAccount {
  const DemoAccount({
    required this.email,
    required this.password,
    required this.name,
    required this.role,
    required this.financeLevel,
    required this.tagline,
    this.age,
    this.ageStatus,
    this.familyLabel,
  });

  factory DemoAccount.fromJson(JsonMap json) => DemoAccount(
    email: readString(json, 'email'),
    password: readString(json, 'password'),
    name: readString(json, 'name'),
    role: readString(json, 'role', 'individual'),
    age: readIntOrNull(json, 'age'),
    ageStatus: readStringOrNull(json, 'age_status'),
    financeLevel: readString(json, 'finance_level', 'beginner'),
    familyLabel: readStringOrNull(json, 'family_label'),
    tagline: readString(json, 'tagline'),
  );

  final String email;
  final String password;
  final String name;
  final String role;
  final int? age;
  final String? ageStatus;
  final String financeLevel;
  final String? familyLabel;
  final String tagline;

  bool get isMinor => ageStatus == 'minor';
}

/// Body of `PATCH /api/auth/me`. Only non-null fields are sent.
class AccountUpdateInput {
  const AccountUpdateInput({
    this.email,
    this.name,
    this.birthDate,
    this.clearBirthDate = false,
    this.financeLevel,
    this.currentPassword,
    this.newPassword,
  });

  final String? email;
  final String? name;

  /// `yyyy-MM-dd`.
  final String? birthDate;
  final bool clearBirthDate;
  final String? financeLevel;
  final String? currentPassword;
  final String? newPassword;

  JsonMap toJson() => <String, dynamic>{
    if (email != null) 'email': email,
    if (name != null) 'name': name,
    if (birthDate != null) 'birth_date': birthDate,
    if (clearBirthDate) 'birth_date': null,
    if (financeLevel != null) 'finance_level': financeLevel,
    if (currentPassword != null) 'current_password': currentPassword,
    if (newPassword != null) 'new_password': newPassword,
  };
}
