import 'package:flutter/material.dart';

import 'sp_colors.dart';
import 'sp_tokens.dart';
import 'sp_typography.dart';

/// Single white-first Material 3 theme locked to the Showroom Pulse brand primitives.
abstract final class SpTheme {
  static ThemeData light() {
    const scheme = ColorScheme(
      brightness: Brightness.light,
      primary: SpColors.primary,
      onPrimary: SpColors.onPrimary,
      secondary: SpColors.cyan,
      onSecondary: SpColors.navy,
      error: SpColors.errorText,
      onError: SpColors.white,
      surface: SpColors.surfaceCanvas,
      onSurface: SpColors.textPrimary,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: SpColors.surfaceCanvas,
      canvasColor: SpColors.surfaceCanvas,
      fontFamily: SpTypography.fontFamily,
      dividerColor: SpColors.borderSubtle,
      splashFactory: InkRipple.splashFactory,
      appBarTheme: const AppBarTheme(
        backgroundColor: SpColors.white,
        foregroundColor: SpColors.navy,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        toolbarHeight: SpTokens.appBarHeight,
        titleTextStyle: SpTypography.headlineMd,
      ),
      dividerTheme: const DividerThemeData(
        color: SpColors.borderSubtle,
        thickness: 1,
        space: 1,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: SpColors.surfaceControl,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: SpTokens.space16,
          vertical: SpTokens.space16,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(SpTokens.radiusControl),
          borderSide: const BorderSide(color: SpColors.borderControl),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(SpTokens.radiusControl),
          borderSide: const BorderSide(color: SpColors.borderFocus, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(SpTokens.radiusControl),
          borderSide: const BorderSide(color: SpColors.errorText, width: 1.5),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(SpTokens.radiusControl),
          borderSide: const BorderSide(color: SpColors.errorText, width: 2),
        ),
      ),
      textTheme: const TextTheme(
        displayLarge: SpTypography.displayLg,
        headlineLarge: SpTypography.headlineLg,
        headlineMedium: SpTypography.headlineMd,
        labelLarge: SpTypography.labelLg,
        bodyMedium: SpTypography.bodyMd,
        bodySmall: SpTypography.labelSm,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: SpColors.white,
        selectedColor: SpColors.navy.withValues(alpha: 0.12),
        checkmarkColor: SpColors.navy,
        shape: const StadiumBorder(),
        side: WidgetStateBorderSide.resolveWith(
          (states) => BorderSide(
            color: states.contains(WidgetState.selected)
                ? SpColors.navy.withValues(alpha: 0.35)
                : SpColors.borderSubtle,
          ),
        ),
        labelStyle: SpTypography.labelSm.copyWith(
          color: SpColors.textPrimary,
        ),
        secondaryLabelStyle: SpTypography.labelSm.copyWith(
          color: SpColors.navy,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
// Authored by: Moazzam Samoo
