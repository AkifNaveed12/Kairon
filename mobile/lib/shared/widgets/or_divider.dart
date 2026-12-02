import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';

/// Hairline — "OR" — hairline separator between two alternative actions.
class OrDivider extends StatelessWidget {
  const OrDivider({super.key, this.padding = const EdgeInsets.symmetric(vertical: AppSpacing.md)});

  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    const line = Expanded(child: Divider(color: AppColors.surfaceElevated, height: 1));
    return Padding(
      padding: padding,
      child: Row(
        children: [
          line,
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: Text('OR', style: AppTypography.labelMd.copyWith(color: AppColors.textSecondary)),
          ),
          line,
        ],
      ),
    );
  }
}
