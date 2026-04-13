import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppThemeController {
  static final ValueNotifier<ThemeMode> themeMode =
      ValueNotifier<ThemeMode>(ThemeMode.light);

  static Future<void> loadForCurrentUser() async {
    final prefs = await SharedPreferences.getInstance();
    final currentUser = prefs.getString('current_user');
    if (currentUser == null || currentUser.isEmpty) {
      themeMode.value = ThemeMode.light;
      return;
    }
    themeMode.value = _parseTheme(prefs.getString('theme_$currentUser'));
  }

  static Future<void> applyUserTheme(String email) async {
    final prefs = await SharedPreferences.getInstance();
    themeMode.value = _parseTheme(prefs.getString('theme_$email'));
  }

  static Future<void> setThemeForUser(String email, ThemeMode mode) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('theme_$email', _toStorage(mode));
    themeMode.value = mode;
  }

  static ThemeMode _parseTheme(String? value) {
    if (value == 'dark') return ThemeMode.dark;
    return ThemeMode.light;
  }

  static String _toStorage(ThemeMode mode) {
    return mode == ThemeMode.dark ? 'dark' : 'light';
  }
}
