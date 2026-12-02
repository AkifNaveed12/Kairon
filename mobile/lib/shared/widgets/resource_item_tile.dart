import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radii.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';

/// Shared resource link card (DESIGN.md §9.4: S15, S16, S17, S18).
class ResourceItemTile extends StatelessWidget {
  const ResourceItemTile({
    super.key,
    required this.icon,
    required this.title,
    required this.meta,
    required this.onTap,
    this.trailingIcon = Symbols.open_in_new,
  });

  final IconData icon;
  final String title;
  final String meta;
  final VoidCallback onTap;
  final IconData trailingIcon;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final bg = dark ? AppColors.darkSurface : AppColors.surface;
    final wellBg = dark ? AppColors.darkSurfaceAlt : AppColors.surfaceElevated;
    final border = dark ? AppColors.darkSurfaceAlt : AppColors.dividerSubtle;
    final fg = dark ? AppColors.onDarkPrimary : AppColors.textPrimary;
    final subFg = dark ? AppColors.onDarkSecondary : AppColors.textSecondary;

    return Semantics(
      button: true,
      label: '$title, $meta',
      child: Material(
        color: bg,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadii.lg,
          side: BorderSide(color: border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(color: wellBg, borderRadius: AppRadii.sm),
                  child: Icon(icon, size: 20, color: dark ? AppColors.accent : AppColors.textSecondary),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.labelLg.copyWith(color: fg, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        meta,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.bodySm.copyWith(color: subFg),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Icon(trailingIcon, size: 18, color: subFg),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
