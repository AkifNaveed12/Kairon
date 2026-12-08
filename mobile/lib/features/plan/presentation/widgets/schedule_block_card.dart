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
  const ScheduleBlockCard({
    super.key,
    required this.block,
    this.isNextUp = false,
    this.onTap,
    this.onMore,
  });

  final ScheduleBlock block;
  final bool isNextUp;
  final VoidCallback? onTap;
  final VoidCallback? onMore;

  @override
  Widget build(BuildContext context) {
    final fixed = block.kind == BlockKind.fixed;
    final session = block.kind == BlockKind.session;
    final current = block.status == BlockStatus.current;
    final done = block.status == BlockStatus.completed;
    final missed = block.status == BlockStatus.missed;
    final accentTime = session && !done && !missed;
    final time = '${formatTimeRange(block.start, block.end)} (${formatDuration(block.duration)})';

    Widget? leadingIcon = switch ((block.kind, block.status)) {
      (BlockKind.fixed, _) => const Icon(Symbols.lock, size: 18, color: AppColors.textSecondary),
      (BlockKind.session, BlockStatus.upcoming) when block.id == 'task-bst-delete' =>
        const Icon(Symbols.schedule, size: 18, color: AppColors.accent),
      (BlockKind.session, BlockStatus.current) => const Icon(Symbols.schedule, size: 18, color: AppColors.accent),
      _ => null,
    };

    Widget? pill(String label, {Color bg = AppColors.surfaceElevated, Color fg = AppColors.textPrimary}) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: AppRadii.full),
      child: Text(label, style: AppTypography.labelMd.copyWith(color: fg)),
    );

    Widget? status = switch (block.status) {
      BlockStatus.completed => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Symbols.check_circle, size: 16, color: AppColors.success),
          const SizedBox(width: 4),
          Text(block.completedNote ?? 'Completed', style: AppTypography.labelLg.copyWith(color: AppColors.success)),
        ],
      ),
      BlockStatus.current => pill('In progress', bg: AppColors.accentSubtle, fg: AppColors.accent),
      BlockStatus.missed => pill('Missed', fg: AppColors.textSecondary),
      BlockStatus.upcoming when block.isRescheduled => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
        decoration: const BoxDecoration(color: AppColors.accentSubtle, borderRadius: AppRadii.full),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Symbols.schedule, size: 13, color: AppColors.accent),
            const SizedBox(width: 4),
            Text('Rescheduled', style: AppTypography.labelMd.copyWith(color: AppColors.accent)),
          ],
        ),
      ),
      BlockStatus.upcoming when isNextUp => pill('Next up'),
      BlockStatus.upcoming when block.tag != null =>
        fixed
            ? Text(block.tag!, style: AppTypography.labelMd.copyWith(color: AppColors.textSecondary))
            : pill(
                block.tag!,
                bg: block.tag == 'Self-check' ? AppColors.accentSubtle : AppColors.surfaceElevated,
                fg: block.tag == 'Self-check' ? AppColors.accent : AppColors.textPrimary,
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
                    if (onMore != null && session) ...[
                      const SizedBox(width: AppSpacing.xs),
                      InkResponse(
                        onTap: onMore,
                        radius: 18,
                        child: const Icon(Symbols.more_horiz, size: 18, color: AppColors.textSecondary),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  block.title,
                  style: AppTypography.bodyLg.copyWith(
                    fontSize: 17,
                    fontWeight: session ? FontWeight.w600 : FontWeight.w500,
                    color: done || missed ? AppColors.textTertiary : AppColors.textPrimary,
                  ),
                ),
                if (block.context != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    block.context!,
                    style: AppTypography.bodyMd.copyWith(
                      color: done || missed ? AppColors.textTertiary : AppColors.textSecondary,
                    ),
                  ),
                ],
                if (block.rescheduleNote != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    block.rescheduleNote!,
                    style: AppTypography.bodySm.copyWith(color: AppColors.accent),
                  ),
                ],
                if (block.resource != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Row(
                    children: [
                      const Icon(Symbols.menu_book, size: 16, color: AppColors.accent),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          block.resource!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.labelLg.copyWith(color: AppColors.textSecondary),
                        ),
                      ),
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
      button: onTap != null,
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: fixed ? AppColors.surfaceElevated.withValues(alpha: 0.75) : AppColors.surface,
          borderRadius: AppRadii.lg,
          border: fixed ? null : Border.all(color: AppColors.dividerSubtle),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            child: current
                ? Stack(
                    children: [
                      content,
                      const Positioned(left: 0, top: 0, bottom: 0, width: 4, child: ColoredBox(color: AppColors.accent)),
                    ],
                  )
                : content,
          ),
        ),
      ),
    );
  }
}

/// Stacked blocks for one day, marking the first upcoming session as "Next up".
class DayTimeline extends StatelessWidget {
  const DayTimeline({
    super.key,
    required this.day,
    this.onBlockTap,
    this.onBlockMore,
    this.showRail = false,
  });
  final DayPlan day;
  final ValueChanged<ScheduleBlock>? onBlockTap;
  final ValueChanged<ScheduleBlock>? onBlockMore;
  final bool showRail;

  @override
  Widget build(BuildContext context) {
    final next = day.current == null ? null : day.nextUp;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, b) in day.blocks.indexed) ...[
          if (i > 0) const SizedBox(height: AppSpacing.md),
          if (!showRail)
            ScheduleBlockCard(
              block: b,
              isNextUp: identical(b, next),
              onTap: onBlockTap != null && b.kind == BlockKind.session ? () => onBlockTap!(b) : null,
              onMore: onBlockMore != null && b.kind == BlockKind.session ? () => onBlockMore!(b) : null,
            )
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 18, right: AppSpacing.sm),
                  child: _TimelineNode(status: b.status, isRescheduled: b.isRescheduled),
                ),
                Expanded(
                  child: ScheduleBlockCard(
                    block: b,
                    isNextUp: identical(b, next),
                    onTap: onBlockTap != null && b.kind == BlockKind.session ? () => onBlockTap!(b) : null,
                    onMore: onBlockMore != null && b.kind == BlockKind.session ? () => onBlockMore!(b) : null,
                  ),
                ),
              ],
            ),
        ],
      ],
    );
  }
}

class _TimelineNode extends StatelessWidget {
  const _TimelineNode({required this.status, required this.isRescheduled});
  final BlockStatus status;
  final bool isRescheduled;

  @override
  Widget build(BuildContext context) {
    if (status == BlockStatus.completed) {
      return const Icon(Symbols.check_circle, size: 16, color: AppColors.success, fill: 1);
    }
    if (status == BlockStatus.current) {
      return Container(
        width: 16,
        height: 16,
        decoration: BoxDecoration(
          color: AppColors.accentWash,
          shape: BoxShape.circle,
          border: Border.all(color: AppColors.accent, width: 3),
        ),
      );
    }
    return Container(
      width: 14,
      height: 14,
      margin: const EdgeInsets.symmetric(horizontal: 1),
      decoration: BoxDecoration(
        color: isRescheduled ? AppColors.accent : AppColors.dividerMuted,
        shape: BoxShape.circle,
      ),
    );
  }
}
