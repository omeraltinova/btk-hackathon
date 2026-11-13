import 'json.dart';

class AuthUser {
  const AuthUser({
    required this.id,
    required this.email,
    required this.name,
    required this.role,
    required this.financeLevel,
    this.parentId,
    this.familyId,
    this.birthDate,
    this.age,
    this.ageStatus,
    this.isDemo = false,
  });

  final String id;
  final String email;
  final String name;
  final String role; // parent | child | individual
  final String financeLevel; // beginner | intermediate | advanced | child
  final String? parentId;
  final String? familyId;
  final String? birthDate;
  final int? age;
  final String? ageStatus; // minor | adult
  final bool isDemo;

  bool get isParent => role == 'parent';
  bool get isChild => role == 'child';
  bool get isIndividual => role == 'individual';
  bool get isMinor => ageStatus == 'minor';
  bool get hasFamily => role != 'individual';

  String get roleLabel {
    switch (role) {
      case 'parent':
        return 'Ebeveyn';
      case 'child':
        return 'Çocuk profili';
      default:
        return 'Bireysel';
    }
  }

  String get financeLevelLabel {
    switch (financeLevel) {
      case 'child':
        return 'Çocuk dili';
      case 'intermediate':
        return 'Orta seviye';
      case 'advanced':
        return 'İleri seviye';
      default:
        return 'Başlangıç';
    }
  }

  factory AuthUser.fromJson(Map<String, dynamic> json) => AuthUser(
    id: asString(json['id']),
    email: asString(json['email']),
    name: asString(json['name']),
    role: asString(json['role'], fallback: 'individual'),
    financeLevel: asString(json['finance_level'], fallback: 'beginner'),
    parentId: asStringOrNull(json['parent_id']),
    familyId: asStringOrNull(json['family_id']),
    birthDate: asStringOrNull(json['birth_date']),
    age: asIntOrNull(json['age']),
    ageStatus: asStringOrNull(json['age_status']),
    isDemo: asBool(json['is_demo']),
  );

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'email': email,
    'name': name,
    'role': role,
    'finance_level': financeLevel,
    'parent_id': parentId,
    'family_id': familyId,
    'birth_date': birthDate,
    'age': age,
    'age_status': ageStatus,
    'is_demo': isDemo,
  };

  AuthUser copyWith({
    String? email,
    String? name,
    String? birthDate,
    String? financeLevel,
  }) => AuthUser(
    id: id,
    email: email ?? this.email,
    name: name ?? this.name,
    role: role,
    financeLevel: financeLevel ?? this.financeLevel,
    parentId: parentId,
    familyId: familyId,
    birthDate: birthDate ?? this.birthDate,
    age: age,
    ageStatus: ageStatus,
    isDemo: isDemo,
  );
}

class TokenResponse {
  const TokenResponse({
    required this.accessToken,
    required this.expiresInDays,
    required this.user,
  });

  final String accessToken;
  final int expiresInDays;
  final AuthUser user;

  factory TokenResponse.fromJson(Map<String, dynamic> json) => TokenResponse(
    accessToken: asString(json['access_token']),
    expiresInDays: asInt(json['expires_in_days'], fallback: 7),
    user: AuthUser.fromJson(asMap(json['user'])),
  );
}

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

  final String email;
  final String password;
  final String name;
  final String role;
  final String financeLevel;
  final String tagline;
  final int? age;
  final String? ageStatus;
  final String? familyLabel;

  factory DemoAccount.fromJson(Map<String, dynamic> json) => DemoAccount(
    email: asString(json['email']),
    password: asString(json['password']),
    name: asString(json['name']),
    role: asString(json['role']),
    financeLevel: asString(json['finance_level']),
    tagline: asString(json['tagline']),
    age: asIntOrNull(json['age']),
    ageStatus: asStringOrNull(json['age_status']),
    familyLabel: asStringOrNull(json['family_label']),
  );
}

class AccountUpdateInput {
  const AccountUpdateInput({
    this.email,
    this.name,
    this.birthDate,
    this.financeLevel,
    this.currentPassword,
    this.newPassword,
  });

  final String? email;
  final String? name;
  final String? birthDate;
  final String? financeLevel;
  final String? currentPassword;
  final String? newPassword;

  Map<String, dynamic> toJson() => <String, dynamic>{
    if (email != null) 'email': email,
    if (name != null) 'name': name,
    'birth_date': birthDate,
    if (financeLevel != null) 'finance_level': financeLevel,
    if (currentPassword != null) 'current_password': currentPassword,
    if (newPassword != null) 'new_password': newPassword,
  };
}
