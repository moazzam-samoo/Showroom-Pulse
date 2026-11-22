import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// ThemeService - Handles theme switching
/// Default theme is Dark (Executive Command Center)
class ThemeService extends GetxService {
  final _isDarkMode = true.obs;

  bool get isDarkMode => _isDarkMode.value;

  /// Called with the new value whenever the user changes the theme, so the
  /// choice can be saved (wired to AppSettings.isDarkTheme at startup).
  void Function(bool isDark)? onChanged;

  /// Applies the saved preference without reporting it as a change.
  void applySaved({required bool isDark}) {
    _isDarkMode.value = isDark;
    Get.changeThemeMode(isDark ? ThemeMode.dark : ThemeMode.light);
  }

  /// Toggle between dark and light theme
  void toggleTheme() => setThemeMode(!_isDarkMode.value);

  /// Set specific theme mode
  void setThemeMode(bool isDark) {
    _isDarkMode.value = isDark;
    Get.changeThemeMode(isDark ? ThemeMode.dark : ThemeMode.light);
    onChanged?.call(isDark);
  }

  /// Get current theme mode
  ThemeMode get themeMode => _isDarkMode.value ? ThemeMode.dark : ThemeMode.light;
}

// Authored by: Moazzam Samoo
