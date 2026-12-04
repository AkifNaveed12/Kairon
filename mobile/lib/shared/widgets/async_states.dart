import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/networking/api_client.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radii.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';

/// Content-shaped placeholder blocks while a list loads (DESIGN.md §9.11 — no full-screen spinners).
class LoadingSkeleton extends StatelessWidget {
  const LoadingSkeleton({super.key, this.blocks = 3, this.height = 120});
  final int blocks;
  final double height;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Loading',
    child: Column(
      children: [
        for (var i = 0; i < blocks; i++)
          Container(
            height: height,
            margin: const EdgeInsets.only(bottom: AppSpacing.lg),
            decoration: const BoxDecoration(color: AppColors.surfaceElevated, borderRadius: AppRadii.lg),
          ),
      ],
    ),
  );
}

/// "Couldn't load …" · "Your data is safe." · Retry (DESIGN.md §9.11). Never raw errors.
class LoadError extends StatelessWidget {
  const LoadError({super.key, required this.what, required this.onRetry});
  final String what;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxl),
    child: Column(
      children: [
        const Icon(Symbols.cloud_off, size: 32, color: AppColors.textSecondary),
        const SizedBox(height: AppSpacing.md),
        Text('Couldn’t load $what', style: AppTypography.headlineSm, textAlign: TextAlign.center),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Your data is safe. Try again.',
          style: AppTypography.bodyMd.copyWith(color: AppColors.textSecondary),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpacing.lg),
        OutlinedButton(onPressed: onRetry, child: const Text('Retry')),
      ],
    ),
  );
}

/// Runs a server action; on failure shows the API's human message in a snackbar. Returns false on failure.
Future<bool> runGuarded(BuildContext context, Future<void> Function() action) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    await action();
    return true;
  } on ApiException catch (e) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(e.message)));
    return false;
  }
}
