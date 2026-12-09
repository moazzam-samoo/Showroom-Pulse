import 'package:flutter/material.dart';

/// White-first mobile color palette derived from `#FFFFFF`, `#0F172A`, and `#06B6D4`.
abstract final class SpColors {
  static const Color white = Color(0xFFFFFFFF);
  static const Color navy = Color(0xFF0F172A);
  static const Color cyan = Color(0xFF06B6D4);

  static const Color primary = navy;
  static const Color onPrimary = white;

  static const Color surfaceCanvas = white;
  static const Color surfaceControl = white;
  static const Color surfaceCard = Color(0xFFE8EDF5);
  static const Color surfaceKpiCyan = Color(0xFFE0F7FA);
  static const Color surfaceSelected = Color(0xFFECECEE);

  static const Color textPrimary = navy;
  static const Color textSecondary = Color(0xFF474D5C);
  static const Color iconDefault = navy;

  static const Color borderSubtle = Color(0xFFE2E3E5);
  static const Color borderControl = Color(0xFF6F747F);
  static const Color borderFocus = navy;

  static const Color actionFill = white;
  static const Color actionInk = navy;
  static const Color accentSelected = cyan;

  static const Color overlayScrim = Color(0x520F172A); // 32% navy scrim
  static const Color successText = Color(0xFF15803D);
  static const Color warningText = Color(0xFFC2410C);
  static const Color errorText = Color(0xFFB3261E);
  static const Color errorSurface = Color(0xFFFDF2F2);
}
// Authored by: Moazzam Samoo
