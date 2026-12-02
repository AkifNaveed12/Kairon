import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utilities/date_time_utils.dart';
import '../../domain/plan_models.dart';

/// One timeline block (DESIGN.md §9.5). Status is always text + icon, never colour alone.
class ScheduleBlockCard extends StatelessWidget {
  const ScheduleBlockCard({super.key, required this.block, this.isNextUp = false});

  final ScheduleBlock block;
  final bool isNextUp;

  @override
  Widget build(BuildContext context) {
    final fixed = block.kind == BlockKind.fixed;
    final session = block.kind == BlockKind.session;
    final current = block.status == BlockStatus.current;
    final done = block.status == BlockStatus.completed;
    final accentTime = session && !done;
    final time = '${formatTimeRange(block.start, block.end)} (${formatDuration(block.duration)})';

    Widget? leadingIcon = switch ((block.kind, block.status)) {
      (BlockKind.fixed, _) => const Icon(Symbols.lock, size: 18, color: AppColors.textSecondary),
      (BlockKind.session, BlockStatus.upcoming) => const Icon(Symbols.schedule, size: 18, color: AppColors.accent),
      _ => null,
    };

    Widget? status = switch (block.status) {
      BlockStatus.completed => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Symbols.check_circle, size: 16, color: AppColors.success),
          const SizedBox(width: 4),
          Text('Completed', style: AppTypography.labelLg.copyWith(color: AppColors.success)),
        ],
      ),
      BlockStatus.current => Text(
        'IN PROGRESS',
        style: AppTypography.labelSm.copyWith(color: AppColors.accent, letterSpacing: 1.2),
      ),
      BlockStatus.upcoming when fixed => Text(
        'Fixed Commitment',
        style: AppTypography.labelLg.copyWith(color: AppColors.textSecondary),
      ),
      _ => null,
    };

    final content = Padding(
      padding: EdgeInsets.fromLTRB(current ? 20 : AppSpacing.lg, 14, AppSpacing.lg, 14),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (leadingIcon != null) ...[leadingIcon, const SizedBox(width: 6)],
                    Expanded(
                      child: Text(
                        time,
                        style: AppTypography.labelLg.copyWith(
                          color: accentTime ? AppColors.accent : AppColors.textSecondary,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                    ),
                    ?status,
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  block.title,
                  style: AppTypography.bodyLg.copyWith(
                    fontSize: 17,
                    fontWeight: session ? FontWeight.w600 : FontWeight.w500,
                    color: done ? AppColors.textTertiary : AppColors.textPrimary,
                  ),
                ),
                if (block.context != null) ...[
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          block.context!,
                          style: AppTypography.bodyMd.copyWith(
                            color: done ? AppColors.textTertiary : AppColors.textSecondary,
                          ),
                        ),
                      ),
                      if (isNextUp)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                          decoration: const BoxDecoration(
                            color: AppColors.surfaceElevated,
                            borderRadius: AppRadii.full,
                          ),
                          child: Text('Next up', style: AppTypography.labelMd),
                        ),
                    ],
                  ),
                ],
                if (block.resource != null && !current) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Row(
                    children: [
                      const Icon(Symbols.menu_book, size: 16, color: AppColors.accent),
                      const SizedBox(width: 6),
                      Text(block.resource!, style: AppTypography.labelLg.copyWith(color: AppColors.textSecondary)),
                    ],
                  ),
                ],
              ],
            ),
          ),
          if (block.kind == BlockKind.buffer) ...[
            const SizedBox(width: AppSpacing.md),
            const Icon(Symbols.directions_walk, size: 22, color: AppColors.textSecondary),
          ],
        ],
      ),
    );

    return Semantics(
      container: true,
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: fixed ? AppColors.surfaceElevated.withValues(alpha: 0.75) : AppColors.surface,
          borderRadius: AppRadii.lg,
          border: fixed ? null : Border.all(color: AppColors.dividerSubtle),
        ),
        child: current
            ? Stack(
                children: [
                  content,
                  const Positioned(left: 0, top: 0, bottom: 0, width: 4, child: ColoredBox(color: AppColors.accent)),
                ],
              )
            : content,
      ),
    );
  }
}

/// Stacked blocks for one day, marking the first upcoming session as "Next up".
class DayTimeline extends StatelessWidget {
  const DayTimeline({super.key, required this.day});
  final DayPlan day;

  @override
  Widget build(BuildContext context) {
    final next = day.current == null ? null : day.nextUp;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, b) in day.blocks.indexed) ...[
          if (i > 0) const SizedBox(height: AppSpacing.md),
          ScheduleBlockCard(block: b, isNextUp: identical(b, next)),
        ],
      ],
    );
  }
}
