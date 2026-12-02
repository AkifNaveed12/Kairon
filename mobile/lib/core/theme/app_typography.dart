import 'package:flutter/painting.dart';

import 'app_colors.dart';

/// DESIGN.md §4 — Hanken Grotesk only, bundled in assets/fonts.
abstract final class AppTypography {
  static const family = 'HankenGrotesk';

  static TextStyle _s(double size, double height, FontWeight weight, [double tracking = 0]) => TextStyle(
    fontFamily: family,
    fontSize: size,
    height: height / size,
    fontWeight: weight,
    letterSpacing: tracking * size,
    color: AppColors.textPrimary,
  );

  static final headlineLg = _s(32, 40, FontWeight.w600, -0.02);
  static final headlineLgMobile = _s(26, 34, FontWeight.w600, -0.02);
  static final headlineMd = _s(22, 28, FontWeight.w600, -0.01);
  static final headlineSm = _s(18, 24, FontWeight.w600);
  static final bodyLg = _s(16, 24, FontWeight.w400);
  static final bodyMd = _s(14, 20, FontWeight.w400);
  static final bodySm = _s(12, 16, FontWeight.w400);
  static final labelLg = _s(14, 20, FontWeight.w500);
  static final labelMd = _s(12, 16, FontWeight.w500, 0.02);
  static final labelSm = _s(11, 14, FontWeight.w500, 0.04);

  /// Focus Mode countdown only (DESIGN.md §4.2).
  static final display = _s(60, 60, FontWeight.w600, -0.03).copyWith(
    fontFeatures: const [FontFeature.tabularFigures()],
  );

  /// Uppercase brand descriptor ("PERSONAL PLANNING SYSTEM").
  static final eyebrow = labelSm.copyWith(letterSpacing: 11 * 0.14, color: AppColors.textSecondary);
}
