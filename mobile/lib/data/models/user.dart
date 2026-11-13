/// Auth and user models (mirrors `frontend/lib/types.ts`).
library;

class AuthUser {
  const AuthUser({
    required this.id,
    required this.email,
    required this.name,
    required this.role,
    required this.parentId,
    required this.familyId,
    required this.birthDate,
    required this.age,
    required this.ageStatus,
    required this.financeLevel,
    required this.isDemo,
  });

  final String id;
  final String email;
  final String name;
  final String role; // parent | child | individual
  final String? parentId;
  final String? familyId;
  final String? birthDate;
  final int? age;
  final String? ageStatus; // minor | adult
  final String financeLevel; // beginner | intermediate | advanced | child
  final bool isDemo;

  factory AuthUser.fromJson(Map<String, dynamic> json) => AuthUser(
        id: json['id'] as String,
        email: json['email'] as String,
        name: json['name'] as String,
        role: json['role'] as String,
        parentId: json['parent_id'] as String?,
        familyId: json['family_id'] as String?,
        birthDate: json['birth_date'] as String?,
        age: json['age'] == null ? null : (json['age'] as num).toInt(),
        ageStatus: json['age_status'] as String?,
        financeLevel: (json['finance_level'] as String?) ?? 'beginner',
        isDemo: (json['is_demo'] as bool?) ?? false,
      );

  Map<String, dynamic> toJson() => {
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

  bool get isMinor => ageStatus == 'minor';

  String get roleLabel => switch (role) {
        'parent' => 'Ebeveyn',
        'child' => 'Çocuk',
        _ => 'Bireysel',
      };
}

class TokenResponse {
  const TokenResponse({
    required this.accessToken,
    required this.tokenType,
    required this.expiresInDays,
    required this.user,
  });

  final String accessToken;
  final String tokenType;
  final int expiresInDays;
  final AuthUser user;

  factory TokenResponse.fromJson(Map<String, dynamic> json) => TokenResponse(
        accessToken: json['access_token'] as String,
        tokenType: json['token_type'] as String,
        expiresInDays: (json['expires_in_days'] as num?)?.toInt() ?? 7,
        user: AuthUser.fromJson(json['user'] as Map<String, dynamic>),
      );
}

class DemoAccount {
  const DemoAccount({
    required this.email,
    required this.password,
    required this.name,
    required this.role,
    required this.age,
    required this.ageStatus,
    required this.financeLevel,
    required this.familyLabel,
    required this.tagline,
  });

  final String email;
  final String password;
  final String name;
  final String role;
  final int? age;
  final String? ageStatus;
  final String financeLevel;
  final String? familyLabel;
  final String tagline;

  factory DemoAccount.fromJson(Map<String, dynamic> json) => DemoAccount(
        email: json['email'] as String,
        password: json['password'] as String,
        name: json['name'] as String,
        role: json['role'] as String,
        age: json['age'] == null ? null : (json['age'] as num).toInt(),
        ageStatus: json['age_status'] as String?,
        financeLevel: (json['finance_level'] as String?) ?? 'beginner',
        familyLabel: json['family_label'] as String?,
        tagline: (json['tagline'] as String?) ?? '',
      );
}
