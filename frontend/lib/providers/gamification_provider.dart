import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class GamificationProvider extends ChangeNotifier {
  SharedPreferences? _prefs;
  String? _userId;
  int xp = 0;
  int streakDays = 0;

  String _key(String name) => _userId == null ? name : 'user_${_userId}_$name';

  Future<void> init({String? userId}) async {
    _prefs = await SharedPreferences.getInstance();
    await loadForUser(userId);
  }

  Future<void> loadForUser(String? userId) async {
    _prefs ??= await SharedPreferences.getInstance();
    _userId = userId;
    if (userId == null || userId.isEmpty) {
      xp = 0;
      streakDays = 0;
      notifyListeners();
      return;
    }
    xp = _prefs?.getInt(_key('xp')) ?? 0;
    streakDays = _prefs?.getInt(_key('streak_days')) ?? 0;
    notifyListeners();
  }

  void clear() {
    _userId = null;
    xp = 0;
    streakDays = 0;
    notifyListeners();
  }

  Future<void> awardXp(int amount) async {
    if (_userId == null || amount <= 0) return;
    xp += amount;
    await _prefs?.setInt(_key('xp'), xp);

    final today = DateTime.now();
    final todayStr = '${today.year}-${today.month}-${today.day}';
    final lastDate = _prefs?.getString(_key('last_activity_date'));

    if (lastDate != todayStr) {
      final yesterday = today.subtract(const Duration(days: 1));
      final yesterdayStr = '${yesterday.year}-${yesterday.month}-${yesterday.day}';
      streakDays = lastDate == yesterdayStr ? streakDays + 1 : 1;
      await _prefs?.setInt(_key('streak_days'), streakDays);
      await _prefs?.setString(_key('last_activity_date'), todayStr);
    }

    notifyListeners();
  }
}