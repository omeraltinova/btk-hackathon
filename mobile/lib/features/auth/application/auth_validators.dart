import 'package:cuzdan_kocu/core/format/date_format.dart';

/// Field checks for the login and register forms. They mirror
/// `backend/app/schemas/auth.py`, so the user sees the same rules before a round
/// trip. The backend stays the source of truth.
abstract final class AuthValidators {
  static const int minPasswordLength = 8;
  static const int maxPasswordLength = 128;
  static const int minNameLength = 2;
  static const int maxNameLength = 120;
  static const int maxEmailLength = 320;
  static const int minAdultAge = 18;
  static const int maxAge = 120;

  static const String _requiredMessage = 'Lütfen bu alanı doldurun.';

  static String? requiredField(String? value) =>
      (value ?? '').trim().isEmpty ? _requiredMessage : null;

  static String? email(String? value) {
    final text = (value ?? '').trim();
    if (text.isEmpty) return _requiredMessage;
    return isValidEmail(text) ? null : 'Geçerli bir e-posta adresi girin.';
  }

  static String? name(String? value) {
    final normalized = normalizeName(value ?? '');
    if (normalized.isEmpty) return _requiredMessage;
    if (normalized.length < minNameLength) {
      return 'Ad soyad en az $minNameLength karakter olmalı.';
    }
    if (normalized.length > maxNameLength) {
      return 'Ad soyad en fazla $maxNameLength karakter olabilir.';
    }
    return null;
  }

  static String? newPassword(String? value) {
    final text = value ?? '';
    if (text.isEmpty) return _requiredMessage;
    if (text.length < minPasswordLength) {
      return 'Şifre en az $minPasswordLength karakter olmalı.';
    }
    if (text.length > maxPasswordLength) {
      return 'Şifre en fazla $maxPasswordLength karakter olabilir.';
    }
    return null;
  }

  /// The birth date is optional; null means none was picked.
  static String? birthDate(DateTime? date) {
    if (date == null) return null;
    final today = istanbulNow();
    final todayDay = DateTime(today.year, today.month, today.day);
    final birthDay = DateTime(date.year, date.month, date.day);
    if (birthDay.isAfter(todayDay)) return 'Doğum tarihi gelecekte olamaz.';
    final age = _ageOn(birthDay, todayDay);
    if (age > maxAge) return 'Doğum tarihi geçerli görünmüyor.';
    if (age < minAdultAge) {
      return 'Ebeveyn veya bireysel hesap için kullanıcı $minAdultAge yaşından büyük olmalı.';
    }
    return null;
  }

  /// Same rule as the backend: an `@` exists and the domain part contains a dot.
  static bool isValidEmail(String raw) {
    final email = raw.trim();
    if (email.length < 3 || email.length > maxEmailLength) return false;
    final at = email.lastIndexOf('@');
    return at >= 0 && email.substring(at + 1).contains('.');
  }

  /// Trims and collapses inner whitespace, as the backend does for names.
  static String normalizeName(String raw) =>
      raw.trim().split(RegExp(r'\s+')).where((part) => part.isNotEmpty).join(' ');

  static int _ageOn(DateTime birth, DateTime day) {
    var age = day.year - birth.year;
    if (day.month < birth.month || (day.month == birth.month && day.day < birth.day)) {
      age--;
    }
    return age;
  }
}
