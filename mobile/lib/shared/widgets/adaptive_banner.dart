import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radii.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';

/// Shared adaptive-feedback banner (DESIGN.md §9.4: S12, S13, S15, S16, S17).
class AdaptiveBanner extends StatelessWidget {
  const AdaptiveBanner({
    super.key,
    required this.lead,
    required this.reason,
    this.actionLabel,
    this.onAction,
    this.onDismiss,
    this.actionBelow = false,
  });

  final String lead;
  final String reason;
  final String? actionLabel;
  final VoidCallback? onAction;
  final VoidCallback? onDismiss;
  final bool actionBelow;

  @override
  Widget build(BuildContext context) {
    final copy = Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: lead,
            style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.textPrimary),
          ),
          TextSpan(text: ' · $reason'),
        ],
      ),
      style: AppTypography.bodyMd.copyWith(fontSize: 14, height: 1.45, color: AppColors.textSecondary),
    );

    return Container(
      padding: EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.md, onDismiss != null ? AppSpacing.xs : AppSpacing.lg, AppSpacing.md),
      decoration: const BoxDecoration(color: AppColors.surfaceElevated, borderRadius: AppRadii.lg),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 2),
            child: Icon(Symbols.tune, size: 20, color: AppColors.accent),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                copy,
                if (actionBelow && onAction != null && actionLabel != null) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: InkWell(
                      onTap: onAction,
                      borderRadius: AppRadii.sm,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Text(
                          actionLabel!,
                          style: AppTypography.labelLg.copyWith(color: AppColors.accent, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (!actionBelow && onAction != null && actionLabel != null)
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(foregroundColor: AppColors.accent, padding: const EdgeInsets.symmetric(horizontal: 8)),
              child: Text(actionLabel!),
            ),
          if (onDismiss != null)
            IconButton(onPressed: onDismiss, tooltip: 'Dismiss', icon: const Icon(Symbols.close, size: 20)),
        ],
      ),
    );
  }
}
