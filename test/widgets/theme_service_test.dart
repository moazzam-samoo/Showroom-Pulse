import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:tahir_showroom/app/core/services/theme_service.dart';

void main() {
  Future<void> pumpApp(WidgetTester tester) async {
    Get.testMode = true;
    await tester.pumpWidget(const GetMaterialApp(home: SizedBox()));
  }

  testWidgets('the saved preference is applied on start', (tester) async {
    await pumpApp(tester);
    final theme = ThemeService();
    theme.applySaved(isDark: false);
    expect(theme.isDarkMode, isFalse);
    expect(theme.themeMode, ThemeMode.light);
  });

  testWidgets('toggling saves the new preference', (tester) async {
    await pumpApp(tester);
    final saved = <bool>[];
    final theme = ThemeService()..onChanged = saved.add;
    theme.applySaved(isDark: true);
    theme.toggleTheme();
    theme.setThemeMode(true);
    expect(saved, [false, true]);
  });
}
