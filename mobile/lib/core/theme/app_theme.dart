import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_radii.dart';
import 'app_typography.dart';

/// DESIGN.md §13 — tokens mapped into Material so screens rarely pass styles.
abstract final class AppTheme {
  static final light = _buildLight();
  static final focusDark = _buildFocusDark();

  static ThemeData _buildLight() {
    const scheme = ColorScheme(
      brightness: Brightness.light,
      primary: AppColors.accent,
      onPrimary: AppColors.onAccent,
      secondary: AppColors.success,
      onSecondary: AppColors.onAccent,
      secondaryContainer: AppColors.surfaceElevated,
      onSecondaryContainer: AppColors.textPrimary,
      error: AppColors.error,
      onError: AppColors.onAccent,
      surface: AppColors.surface,
      onSurface: AppColors.textPrimary,
      onSurfaceVariant: AppColors.textSecondary,
      surfaceContainerHighest: AppColors.surfaceElevated,
      outline: AppColors.dividerMuted,
      outlineVariant: AppColors.dividerSubtle,
      shadow: AppColors.shadow,
      scrim: AppColors.scrim,
    );

    final textTheme = TextTheme(
      headlineLarge: AppTypography.headlineLg,
      headlineMedium: AppTypography.headlineLgMobile,
      headlineSmall: AppTypography.headlineMd,
      titleLarge: AppTypography.headlineSm,
      bodyLarge: AppTypography.bodyLg,
      bodyMedium: AppTypography.bodyMd,
      bodySmall: AppTypography.bodySm,
      labelLarge: AppTypography.labelLg,
      labelMedium: AppTypography.labelMd,
      labelSmall: AppTypography.labelSm,
    );

    final buttonLabel = AppTypography.labelLg.copyWith(fontSize: 15, fontWeight: FontWeight.w600);
    const buttonShape = RoundedRectangleBorder(borderRadius: AppRadii.md);
    const buttonSize = Size.fromHeight(52);

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      fontFamily: AppTypography.family,
      textTheme: textTheme,
      scaffoldBackgroundColor: AppColors.canvas,
      splashFactory: NoSplash.splashFactory,
      iconTheme: const IconThemeData(weight: 400, color: AppColors.textPrimary),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: AppColors.accent,
        selectionColor: AppColors.accent.withValues(alpha: 0.2),
        selectionHandleColor: AppColors.accent,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: buttonSize,
          shape: buttonShape,
          textStyle: buttonLabel,
          elevation: 0,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: buttonSize,
          shape: buttonShape,
          textStyle: buttonLabel,
          backgroundColor: AppColors.surface,
          foregroundColor: AppColors.textPrimary,
          side: const BorderSide(color: AppColors.dividerSubtle),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.textSecondary,
          textStyle: AppTypography.labelLg,
          minimumSize: const Size(48, 48),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(foregroundColor: AppColors.textPrimary, minimumSize: const Size(48, 48)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.canvas,
        hintStyle: AppTypography.bodyLg.copyWith(color: AppColors.textTertiary),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        border: const OutlineInputBorder(borderRadius: AppRadii.sm, borderSide: BorderSide.none),
        enabledBorder: const OutlineInputBorder(borderRadius: AppRadii.sm, borderSide: BorderSide.none),
        focusedBorder: const OutlineInputBorder(
          borderRadius: AppRadii.sm,
          borderSide: BorderSide(color: AppColors.accent),
        ),
        errorBorder: const OutlineInputBorder(
          borderRadius: AppRadii.sm,
          borderSide: BorderSide(color: AppColors.error),
        ),
      ),
      menuTheme: const MenuThemeData(
        style: MenuStyle(
          backgroundColor: WidgetStatePropertyAll(AppColors.surface),
          shape: WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: AppRadii.md)),
          elevation: WidgetStatePropertyAll(4),
          shadowColor: WidgetStatePropertyAll(AppColors.shadow),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.textPrimary,
        contentTextStyle: AppTypography.bodyMd.copyWith(color: AppColors.canvas),
        actionTextColor: AppColors.accent,
        shape: const RoundedRectangleBorder(borderRadius: AppRadii.md),
      ),
      datePickerTheme: const DatePickerThemeData(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: AppRadii.xl),
      ),
    );
  }

  /// Dark theme dedicated to Focus Mode (S18, DESIGN.md §3.4 & §13).
  static ThemeData _buildFocusDark() {
    const scheme = ColorScheme(
      brightness: Brightness.dark,
      primary: AppColors.accent,
      onPrimary: AppColors.onAccent,
      secondary: AppColors.success,
      onSecondary: AppColors.onAccent,
      secondaryContainer: AppColors.darkSurfaceAlt,
      onSecondaryContainer: AppColors.onDarkPrimary,
      error: AppColors.error,
      onError: AppColors.onAccent,
      surface: AppColors.darkSurface,
      onSurface: AppColors.onDarkPrimary,
      onSurfaceVariant: AppColors.onDarkSecondary,
      surfaceContainerHighest: AppColors.darkSurfaceAlt,
      outline: AppColors.dividerMuted,
      outlineVariant: AppColors.darkSurfaceAlt,
      shadow: AppColors.darkCanvas,
      scrim: AppColors.scrim,
    );

    final base = _buildLight();
    return base.copyWith(
      brightness: Brightness.dark,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.darkCanvas,
      iconTheme: const IconThemeData(weight: 400, color: AppColors.onDarkPrimary),
      textTheme: base.textTheme.apply(
        bodyColor: AppColors.onDarkPrimary,
        displayColor: AppColors.onDarkPrimary,
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(52),
          shape: const RoundedRectangleBorder(borderRadius: AppRadii.md),
          textStyle: AppTypography.labelLg.copyWith(fontSize: 15, fontWeight: FontWeight.w600),
          backgroundColor: AppColors.darkSurfaceAlt,
          foregroundColor: AppColors.onDarkPrimary,
          side: BorderSide(color: AppColors.dividerMuted.withValues(alpha: 0.25)),
        ),
      ),
      inputDecorationTheme: base.inputDecorationTheme.copyWith(
        fillColor: AppColors.darkSurfaceAlt,
        hintStyle: AppTypography.bodyLg.copyWith(color: AppColors.onDarkSecondary),
      ),
    );
  }
}
