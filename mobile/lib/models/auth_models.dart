/// Authentication, user profile, and demo account models matching FastAPI `/api/auth/*`.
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

  final String id;
  final String email;
  final String name;
  final String role; // 'parent' | 'child' | 'individual'
  final String? parentId;
  final String? familyId;
  final String? birthDate;
  final int? age;
  final String? ageStatus; // 'minor' | 'adult' | null
  final String
  financeLevel; // 'beginner' | 'intermediate' | 'advanced' | 'child'
  final bool isDemo;

  bool get isMinor => ageStatus == 'minor';
  bool get isParent => role == 'parent';
  bool get isChild => role == 'child';
  bool get isIndividual => role == 'individual';

  factory AuthUser.fromJson(Map<String, dynamic> json) {
    return AuthUser(
      id: json['id'] as String,
      email: json['email'] as String,
      name: json['name'] as String,
      role: json['role'] as String,
      parentId: json['parent_id'] as String?,
      familyId: json['family_id'] as String?,
      birthDate: json['birth_date'] as String?,
      age: (json['age'] as num?)?.toInt(),
      ageStatus: json['age_status'] as String?,
      financeLevel: (json['finance_level'] as String?) ?? 'beginner',
      isDemo: (json['is_demo'] as bool?) ?? false,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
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
    required this.tokenType,
    required this.expiresInDays,
    required this.user,
  });

  final String accessToken;
  final String tokenType;
  final int expiresInDays;
  final AuthUser user;

  factory TokenResponse.fromJson(Map<String, dynamic> json) {
    return TokenResponse(
      accessToken: json['access_token'] as String,
      tokenType: (json['token_type'] as String?) ?? 'bearer',
      expiresInDays: (json['expires_in_days'] as num?)?.toInt() ?? 7,
      user: AuthUser.fromJson(json['user'] as Map<String, dynamic>),
    );
  }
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
  final int? age;
  final String? ageStatus;
  final String financeLevel;
  final String? familyLabel;
  final String tagline;

  factory DemoAccount.fromJson(Map<String, dynamic> json) {
    return DemoAccount(
      email: json['email'] as String,
      password: json['password'] as String,
      name: json['name'] as String,
      role: json['role'] as String,
      age: (json['age'] as num?)?.toInt(),
      ageStatus: json['age_status'] as String?,
      financeLevel: (json['finance_level'] as String?) ?? 'beginner',
      familyLabel: json['family_label'] as String?,
      tagline: (json['tagline'] as String?) ?? '',
    );
  }
}

class ActiveChildProfile {
  const ActiveChildProfile({required this.backendToken, required this.user});

  final String backendToken;
  final AuthUser user;

  factory ActiveChildProfile.fromJson(Map<String, dynamic> json) {
    return ActiveChildProfile(
      backendToken: json['backendToken'] as String,
      user: AuthUser.fromJson(json['user'] as Map<String, dynamic>),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'backendToken': backendToken,
    'user': user.toJson(),
  };
}
