import 'package:shared_preferences/shared_preferences.dart';

class SessionManager {
  static const _currentUserKey = 'current_user';
  static const _lastActiveKey = 'last_active_at';
  static const inactivityLimit = Duration(days: 5);

  static Future<void> markActive() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_lastActiveKey, DateTime.now().millisecondsSinceEpoch);
  }

  static Future<void> onLogin(String userEmail) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_currentUserKey, userEmail);
    await markActive();
  }

  static Future<bool> hasValidSession() async {
    final prefs = await SharedPreferences.getInstance();
    final currentUser = prefs.getString(_currentUserKey);
    if (currentUser == null || currentUser.isEmpty) return false;

    final lastActiveMs = prefs.getInt(_lastActiveKey);
    if (lastActiveMs == null) {
      await markActive();
      return true;
    }

    final lastActive = DateTime.fromMillisecondsSinceEpoch(lastActiveMs);
    final inactiveFor = DateTime.now().difference(lastActive);

    if (inactiveFor > inactivityLimit) {
      await clearSession();
      return false;
    }

    await markActive();
    return true;
  }

  static Future<void> clearSession() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_currentUserKey);
    await prefs.remove(_lastActiveKey);
  }
}
