import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';

const _kToken = 'cuzdan_kocu.jwt';
const _kUserJson = 'cuzdan_kocu.user';
const _kActiveChildToken = 'cuzdan_kocu.active_child_token';
const _kActiveChildJson = 'cuzdan_kocu.active_child';
const _kThemeMode = 'cuzdan_kocu.theme_mode';
const _kAutoRead = 'cuzdan_kocu.auto_read';
const _kEmailToggle = 'cuzdan_kocu.email_weekly';

class AuthStore extends ChangeNotifier {
  AuthStore(this._secure, this._prefs) {
    _init();
  }

  final FlutterSecureStorage _secure;
  final SharedPreferences _prefs;

  AuthUser? _user;
  String? _token;
  AuthUser? _activeChild;
  String? _activeChildToken;
  bool _ready = false;

  AuthUser? get user => _user;
  String? get token => _token;
  AuthUser? get activeChild => _activeChild;
  bool get ready => _ready;
  bool get isLoggedIn => _token != null && _user != null;
  AuthUser get effectiveUser => _activeChild ?? _user!;
  String? get effectiveToken => _activeChildToken ?? _token;
  bool get isKid => effectiveUser.isKid;

  Future<void> _init() async {
    _token = await _secure.read(key: _kToken);
    final userJson = await _secure.read(key: _kUserJson);
    if (userJson != null && userJson.isNotEmpty) {
      try {
        final decoded = jsonDecode(userJson) as Map<String, dynamic>;
        _user = AuthUser.fromJson(decoded);
      } catch (_) {
        _user = null;
      }
    }
    _activeChildToken = await _secure.read(key: _kActiveChildToken);
    final childJson = await _secure.read(key: _kActiveChildJson);
    if (childJson != null && childJson.isNotEmpty) {
      try {
        final decoded = jsonDecode(childJson) as Map<String, dynamic>;
        _activeChild = AuthUser.fromJson(decoded);
      } catch (_) {
        _activeChild = null;
      }
    }
    _ready = true;
    notifyListeners();
  }

  Future<void> setSession(TokenResponse resp) async {
    _token = resp.accessToken;
    _user = resp.user;
    await _secure.write(key: _kToken, value: _token);
    await _secure.write(key: _kUserJson, value: jsonEncode(_userToJson(resp.user)));
    await _clearActiveChildStorage();
    _activeChild = null;
    _activeChildToken = null;
    notifyListeners();
  }

  Future<void> setActiveChild(TokenResponse resp) async {
    _activeChildToken = resp.accessToken;
    _activeChild = resp.user;
    await _secure.write(key: _kActiveChildToken, value: _activeChildToken);
    await _secure.write(key: _kActiveChildJson, value: jsonEncode(_userToJson(resp.user)));
    notifyListeners();
  }

  Future<void> clearActiveChild() async {
    _activeChild = null;
    _activeChildToken = null;
    await _clearActiveChildStorage();
    notifyListeners();
  }

  Future<void> _clearActiveChildStorage() async {
    await _secure.delete(key: _kActiveChildToken);
    await _secure.delete(key: _kActiveChildJson);
  }

  Future<void> logout() async {
    _token = null;
    _user = null;
    _activeChild = null;
    _activeChildToken = null;
    await _secure.delete(key: _kToken);
    await _secure.delete(key: _kUserJson);
    await _clearActiveChildStorage();
    notifyListeners();
  }

  String get themeMode => _prefs.getString(_kThemeMode) ?? 'system';

  Future<void> setThemeMode(String mode) async {
    await _prefs.setString(_kThemeMode, mode);
    notifyListeners();
  }

  bool get autoRead => _prefs.getBool(_kAutoRead) ?? false;

  Future<void> setAutoRead(bool v) async {
    await _prefs.setBool(_kAutoRead, v);
    notifyListeners();
  }

  bool get emailWeekly => _prefs.getBool(_kEmailToggle) ?? false;

  Future<void> setEmailWeekly(bool v) async {
    await _prefs.setBool(_kEmailToggle, v);
    notifyListeners();
  }

  Map<String, dynamic> _userToJson(AuthUser u) => {
        'id': u.id,
        'email': u.email,
        'name': u.name,
        'role': u.role,
        'parent_id': u.parentId,
        'family_id': u.familyId,
        'birth_date': u.birthDate,
        'age': u.age,
        'age_status': u.ageStatus,
        'finance_level': u.financeLevel,
        'is_demo': u.isDemo,
      };
}
