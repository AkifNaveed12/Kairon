import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_elevation.dart';
import '../../core/theme/app_radii.dart';
import '../../core/theme/app_typography.dart';

/// Segmented control (DESIGN.md §9.8): `surfaceElevated` track, selected segment on `surface` with elevation.
class SegmentedTabs<T> extends StatelessWidget {
  const SegmentedTabs({
    super.key,
    required this.values,
    required this.selected,
    required this.label,
    required this.onChanged,
  });

  final List<T> values;
  final T selected;
  final String Function(T) label;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: const BoxDecoration(color: AppColors.surfaceElevated, borderRadius: AppRadii.md),
      child: Row(
        children: [
          for (final v in values)
            Expanded(
              child: Semantics(
                selected: selected == v,
                button: true,
                child: InkWell(
                  onTap: () => onChanged(v),
                  borderRadius: AppRadii.sm,
                  child: AnimatedContainer(
                    duration: MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : const Duration(milliseconds: 150),
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    decoration: BoxDecoration(
                      color: selected == v ? AppColors.surface : Colors.transparent,
                      borderRadius: AppRadii.sm,
                      boxShadow: selected == v ? AppElevation.level2 : null,
                    ),
                    child: Text(
                      label(v),
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.labelLg.copyWith(
                        fontWeight: selected == v ? FontWeight.w600 : FontWeight.w500,
                        color: selected == v ? AppColors.textPrimary : AppColors.textSecondary,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
