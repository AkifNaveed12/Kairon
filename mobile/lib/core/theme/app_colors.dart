import 'package:flutter/painting.dart';

/// DESIGN.md §3 — the only file allowed to contain hex values.
abstract final class AppColors {
  // Core light tokens (§3.1).
  static const canvas = Color(0xFFFAF8F4);
  static const surface = Color(0xFFFFFEFC);
  static const surfaceElevated = Color(0xFFEEE9E0);
  static const dividerMuted = Color(0xFFC9B89D);
  static const textPrimary = Color(0xFF171513);
  static const textSecondary = Color(0xFF3A2E27);
  static const accent = Color(0xFFC97B4A);
  static const success = Color(0xFF7A9E7E);

  // Derived tokens (§3.2).
  static const accentSubtle = Color(0xFFF4E4D8);
  static const accentWash = Color(0xFFFFF8F4); // selected-card fill (S04)
  static const successSubtle = Color(0xFFE6EDE4);
  static const textTertiary = Color(0xA33A2E27); // textSecondary @ 64 %
  static const dividerSubtle = Color(0x66C9B89D); // dividerMuted @ 40 %
  static const scrim = Color(0x66171513);
  static const onAccent = surface;

  // Semantic (§3.3).
  static const error = Color(0xFFB3412E);
  static const errorSubtle = Color(0x1FB3412E); // error @ 12 %

  // Focus Mode (§3.4).
  static const darkCanvas = Color(0xFF171513);
  static const darkSurface = Color(0xFF1E1B19);
  static const darkSurfaceAlt = Color(0xFF262220);
  static const onDarkPrimary = Color(0xFFFAF8F4);
  static const onDarkSecondary = dividerMuted;

  // Warm shadow tint used by AppElevation (§7).
  static const shadow = Color(0xFF3A2E27);
}
