import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppState extends ChangeNotifier {
  AppState(this._prefs);

  final SharedPreferences _prefs;

  static const _kSeenInsights = 'cuzdan_kocu.seen_insights';
  static const _kQuizDate = 'cuzdan_kocu.quiz_date';
  static const _kQuizScore = 'cuzdan_kocu.quiz_score';
  static const _kTourSeen = 'cuzdan_kocu.tour_seen';

  Set<String> get seenInsights {
    final raw = _prefs.getStringList(_kSeenInsights) ?? [];
    return raw.toSet();
  }

  Future<void> markInsightsSeen(List<String> ids) async {
    await _prefs.setStringList(_kSeenInsights, ids);
    notifyListeners();
  }

  bool get tourSeen => _prefs.getBool(_kTourSeen) ?? false;

  Future<void> setTourSeen(bool v) async {
    await _prefs.setBool(_kTourSeen, v);
    notifyListeners();
  }

  String? get quizDate => _prefs.getString(_kQuizDate);

  int get quizScore => _prefs.getInt(_kQuizScore) ?? 0;

  Future<void> saveQuizResult(String date, int score) async {
    await _prefs.setString(_kQuizDate, date);
    await _prefs.setInt(_kQuizScore, score);
    notifyListeners();
  }
}
