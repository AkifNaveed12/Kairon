import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radii.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';

/// Checkable task/step item card (DESIGN.md §9.7: S16, S17, S18).
/// Adapts automatically to light workspace and dark Focus Mode.
class ChecklistItemCard extends StatelessWidget {
  const ChecklistItemCard({
    super.key,
    required this.title,
    required this.completed,
    required this.onToggle,
    this.subtitle,
    this.subtitleAccent = false,
    this.isHighlighted = false,
    this.badge,
    this.onTap,
  });

  final String title;
  final String? subtitle;
  final bool subtitleAccent;
  final bool completed;
  final bool isHighlighted;
  final String? badge;
  final VoidCallback onToggle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final bg = dark ? AppColors.darkSurface : AppColors.surface;
    final border = dark ? AppColors.darkSurfaceAlt : AppColors.dividerSubtle;
    final primaryFg = dark ? AppColors.onDarkPrimary : AppColors.textPrimary;
    final mutedFg = dark ? AppColors.onDarkSecondary : AppColors.textTertiary;
    final subFg = dark ? AppColors.onDarkSecondary : AppColors.textSecondary;

    final inner = Padding(
      padding: EdgeInsets.fromLTRB(isHighlighted && !completed ? 18 : AppSpacing.lg, 14, AppSpacing.lg, 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            checked: completed,
            button: true,
            label: 'Mark $title ${completed ? 'incomplete' : 'complete'}',
            excludeSemantics: true,
            child: InkWell(
              onTap: onToggle,
              borderRadius: AppRadii.xs,
              child: Padding(
                padding: const EdgeInsets.only(top: 1, right: AppSpacing.md),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    color: completed ? AppColors.success : (dark ? AppColors.darkSurfaceAlt : AppColors.surfaceElevated),
                    borderRadius: AppRadii.xs,
                    border: completed ? null : Border.all(color: dark ? AppColors.darkSurfaceAlt : AppColors.dividerMuted),
                  ),
                  child: completed ? const Icon(Symbols.check, size: 16, color: AppColors.onAccent) : null,
                ),
              ),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: AppTypography.bodyLg.copyWith(
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                          color: completed ? mutedFg : primaryFg,
                          decoration: completed ? TextDecoration.lineThrough : null,
                          decorationColor: mutedFg,
                        ),
                      ),
                    ),
                    if (badge != null && !completed) ...[
                      const SizedBox(width: AppSpacing.sm),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: dark ? AppColors.darkSurfaceAlt : AppColors.accentSubtle,
                          borderRadius: AppRadii.full,
                        ),
                        child: Text(
                          badge!,
                          style: AppTypography.labelSm.copyWith(color: AppColors.accent, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ],
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    subtitle!,
                    style: AppTypography.bodySm.copyWith(
                      color: completed
                          ? (dark ? AppColors.success : AppColors.textTertiary)
                          : (subtitleAccent ? AppColors.accent : subFg),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: AppRadii.lg,
        border: Border.all(color: border),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap ?? onToggle,
          child: isHighlighted && !completed
              ? Stack(
                  children: [
                    inner,
                    const Positioned(left: 0, top: 0, bottom: 0, width: 4, child: ColoredBox(color: AppColors.accent)),
                  ],
                )
              : inner,
        ),
      ),
    );
  }
}
