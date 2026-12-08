import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../goals/data/goals_repository.dart';
import '../../../goals/data/weekly_targets_repository.dart';
import '../../../goals/domain/goal_models.dart';
import '../../../../app/workspace_shell.dart';
import '../../../../core/routing/app_router.dart';
import '../../../../core/sync/sync_controller.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_elevation.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utilities/date_time_utils.dart';
import '../../../../shared/widgets/adaptive_banner.dart';
import '../../../../shared/widgets/async_states.dart';
import '../../../profile/data/profile_repository.dart';
import '../../../settings/presentation/widgets/planning_preferences_sheet.dart';
import '../../../tasks/presentation/widgets/quick_add_sheet.dart';
import '../../data/plan_repository.dart';
import '../../domain/plan_models.dart';
import '../widgets/day_strip.dart';
import '../widgets/month_calendar.dart';
import '../widgets/reschedule_sheet.dart';
import '../widgets/schedule_block_card.dart';

enum PlanHorizon {
  today('Today'),
  week('Week'),
  month('Month'),
  upcoming('Upcoming');

  const PlanHorizon(this.label);
  final String label;

  static PlanHorizon fromParam(String? value) => switch (value) {
    'today' => PlanHorizon.today,
    'upcoming' => PlanHorizon.upcoming,
    'month' => PlanHorizon.month,
    _ => PlanHorizon.week,
  };
}

/// S13 & S21 — Unified Plan screen (Today / Week / Upcoming horizons, DESIGN.md §14).
class PlanScreen extends ConsumerStatefulWidget {
  const PlanScreen({super.key, this.initialHorizon = PlanHorizon.week});

  final PlanHorizon initialHorizon;

  @override
  ConsumerState<PlanScreen> createState() => _PlanScreenState();
}

class _PlanScreenState extends ConsumerState<PlanScreen> {
  late DateTime _weekStart = startOfWeek(DateTime.now());
  late int _selectedDay = DateTime.now().weekday - 1;
  late PlanHorizon _horizon = widget.initialHorizon;
  bool _bannerDismissed = false;

  @override
  void didUpdateWidget(covariant PlanScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialHorizon != oldWidget.initialHorizon) {
      _horizon = widget.initialHorizon;
    }
  }

  void _shiftWeek(int deltaDays) {
    setState(() {
      _weekStart = _weekStart.add(Duration(days: deltaDays));
      _selectedDay = 0;
    });
  }

  void _jumpToToday() {
    final now = DateTime.now();
    setState(() {
      _weekStart = startOfWeek(now);
      _selectedDay = now.weekday - 1;
    });
  }

  void _openBlockActions(ScheduleBlock block, int? planningVersion) {
    final taskId = block.taskId ?? block.id ?? 'task-bst-delete';
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.md, AppSpacing.lg, AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: const BoxDecoration(color: AppColors.dividerMuted, borderRadius: AppRadii.full),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(block.title, style: AppTypography.headlineSm),
              const SizedBox(height: AppSpacing.xs),
              Text(
                '${formatTimeRange(block.start, block.end)} (${formatDuration(block.duration)})',
                style: AppTypography.bodyMd.copyWith(color: AppColors.textSecondary),
              ),
              const SizedBox(height: AppSpacing.lg),
              ListTile(
                leading: const Icon(Symbols.visibility),
                title: const Text('Open task detail'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  context.push(AppRoutes.taskDetailPath(taskId, branchPrefix: AppRoutes.plan));
                },
              ),
              if (block.kind == BlockKind.session && block.id != null)
                ListTile(
                  leading: Icon(block.isLocked ? Symbols.lock_open : Symbols.lock),
                  title: Text(block.isLocked ? 'Unlock block' : 'Lock block'),
                  onTap: () async {
                    Navigator.pop(sheetContext);
                    final ok = await runGuarded(
                      context,
                      () => ref.read(planRepositoryProvider).setBlockLocked(
                        block.id!,
                        locked: !block.isLocked,
                        version: block.version,
                        planningVersion: planningVersion,
                      ),
                    );
                    if (ok) {
                      ref
                        ..invalidate(weekPlanProvider(_weekStart))
                        ..invalidate(todayPlanProvider);
                    }
                  },
                ),
              if (block.kind == BlockKind.session &&
                  block.id != null &&
                  block.status != BlockStatus.completed &&
                  block.status != BlockStatus.missed)
                ListTile(
                  leading: const Icon(Symbols.edit_calendar),
                  title: const Text('Reschedule window'),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    showBlockRescheduleSheet(context, ref, block, planningVersion: planningVersion);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final planAsync = ref.watch(weekPlanProvider(_weekStart));
    final today = DateTime.now();
    final isUpcoming = _horizon == PlanHorizon.upcoming;

    return Scaffold(
      appBar: const WorkspaceRootAppBar(tab: WorkspaceTab.plan),
      body: RefreshIndicator(
        color: AppColors.accent,
        onRefresh: () async {
          await ref.read(syncControllerProvider.notifier).flush(forceRetryFailed: true);
          return ref.refresh(weekPlanProvider(_weekStart).future);
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, AppSpacing.sm, AppSpacing.gutter, 96),
          children: [
            _Header(
              isUpcoming: isUpcoming,
              onAction: () => isUpcoming
                  ? showPlanningPreferencesSheet(
                      context,
                      ref,
                      initial: ref.read(profileProvider).value?.preferences ?? const PlanningPreferences(),
                    )
                  : showQuickAddSheet(context),
            ),
            const SizedBox(height: AppSpacing.md),
            _SegmentedHorizon(
              horizon: _horizon,
              onChanged: (h) => setState(() => _horizon = h),
            ),
            const SizedBox(height: AppSpacing.lg),
            if (_horizon == PlanHorizon.month)
              MonthCalendar(
                dayBuilder: (day) => _DaySection(
                  day: day,
                  isToday: DateUtils.isSameDay(day.date, today),
                  isTomorrow: DateUtils.isSameDay(day.date, today.add(const Duration(days: 1))),
                  upcomingStyle: false,
                  onBlockTap: (b) {
                    if (b.kind == BlockKind.fixed) return;
                    context.push(AppRoutes.taskDetailPath(b.taskId ?? b.id!, branchPrefix: AppRoutes.plan));
                  },
                  onBlockMore: (b) => _openBlockActions(b, null),
                  onQuickReschedule: (b) => showBlockRescheduleSheet(context, ref, b),
                ),
              )
            else
            ...planAsync.when(
              loading: () => const [_PlanSkeleton()],
              error: (_, _) => [_PlanError(onRetry: () => ref.invalidate(weekPlanProvider(_weekStart)))],
              data: (plan) {
                final weekEnd = _weekStart.add(const Duration(days: 6));
                final rangeLabel =
                    '${DateFormat('MMM d').format(_weekStart)} – ${DateFormat('MMM d').format(weekEnd)}';
                final todayIndex = plan.days.indexWhere((d) => DateUtils.isSameDay(d.date, today));
                final visibleDays = switch (_horizon) {
                  PlanHorizon.today => [plan.days[_selectedDay]],
                  PlanHorizon.week || PlanHorizon.month => plan.days.sublist(_selectedDay),
                  PlanHorizon.upcoming => plan.days.sublist(_selectedDay),
                };

                return [
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.xs,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            onPressed: () => _shiftWeek(-7),
                            tooltip: 'Previous week',
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(Symbols.chevron_left, size: 22),
                          ),
                          Text(rangeLabel, style: AppTypography.headlineSm.copyWith(fontSize: 19)),
                          IconButton(
                            onPressed: () => _shiftWeek(7),
                            tooltip: 'Next week',
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(Symbols.chevron_right, size: 22),
                          ),
                        ],
                      ),
                      if (isUpcoming)
                        TextButton(
                          onPressed: _jumpToToday,
                          style: TextButton.styleFrom(foregroundColor: AppColors.accent),
                          child: const Text('Jump to today'),
                        )
                      else
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 6),
                          decoration: const BoxDecoration(
                            color: AppColors.surfaceElevated,
                            borderRadius: AppRadii.full,
                          ),
                          child: Text(
                            '${plan.sessionCount} sessions · ${formatDuration(plan.plannedTime)}',
                            style: AppTypography.labelMd.copyWith(color: AppColors.textPrimary),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  DayStrip(
                    days: [for (final d in plan.days) d.date],
                    selected: _selectedDay,
                    todayIndex: todayIndex >= 0 ? todayIndex : null,
                    sessionCounts: [for (final d in plan.days) d.sessions.length],
                    onSelected: (i) => setState(() => _selectedDay = i),
                  ),
                  _WeeklyTargetsCard(weekStart: _weekStart),
                  if (isUpcoming) ...[
                    const SizedBox(height: AppSpacing.lg),
                    _UpcomingSummaryCard(
                      plan: plan,
                      onOpenRoadmap: () => context.go(
                        plan.primaryGoalId != null ? AppRoutes.goalDetailPath(plan.primaryGoalId!) : AppRoutes.goals,
                      ),
                    ),
                  ] else if (plan.change != null && !_bannerDismissed) ...[
                    const SizedBox(height: AppSpacing.lg),
                    AdaptiveBanner(
                      lead: 'Plan updated',
                      reason: plan.change!,
                      actionLabel: 'View details',
                      actionBelow: true,
                      onAction: () => context.go('${AppRoutes.today}?changed=1'),
                      onDismiss: () => setState(() => _bannerDismissed = true),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.xl),
                  for (final (idx, day) in visibleDays.indexed) ...[
                    if (idx > 0) const SizedBox(height: AppSpacing.xl),
                    _DaySection(
                      day: day,
                      isToday: DateUtils.isSameDay(day.date, today),
                      isTomorrow: DateUtils.isSameDay(day.date, today.add(const Duration(days: 1))),
                      upcomingStyle: isUpcoming,
                      onBlockTap: (b) {
                        if (b.kind == BlockKind.fixed) return;
                        context.push(
                          AppRoutes.taskDetailPath(b.taskId ?? b.id ?? 'task-bst-delete', branchPrefix: AppRoutes.plan),
                        );
                      },
                      onBlockMore: (b) => _openBlockActions(b, plan.planningVersion),
                      onQuickReschedule: (b) => showBlockRescheduleSheet(
                        context,
                        ref,
                        b,
                        planningVersion: plan.planningVersion,
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.xl),
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    decoration: const BoxDecoration(
                      color: AppColors.surfaceElevated,
                      borderRadius: AppRadii.lg,
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(isUpcoming ? Symbols.alt_route : Symbols.info, size: 20, color: AppColors.accent),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Text(
                            isUpcoming
                                ? 'All future sessions are dynamically spaced to keep evening workload under 2 hours.'
                                : 'Tap any planned session to move, adjust duration, or skip. Kairon automatically rebalances your remaining week.',
                            style: AppTypography.bodyMd.copyWith(color: AppColors.textSecondary, height: 1.45),
                          ),
                        ),
                      ],
                    ),
                  ),
                ];
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.isUpcoming, required this.onAction});
  final bool isUpcoming;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!isUpcoming) ...[
                Text(
                  'SCHEDULE & HORIZON',
                  style: AppTypography.labelSm.copyWith(color: AppColors.textSecondary, letterSpacing: 1.1),
                ),
                const SizedBox(height: 2),
                Text('Plan', style: AppTypography.headlineLg),
              ] else ...[
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.xs,
                  children: [
                    Text('Plan', style: AppTypography.headlineLg),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: const BoxDecoration(color: AppColors.successSubtle, borderRadius: AppRadii.full),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: const BoxDecoration(color: AppColors.success, shape: BoxShape.circle),
                          ),
                          const SizedBox(width: 6),
                          Text('Updated just now', style: AppTypography.labelMd),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  'Your upcoming work and calendar balance',
                  style: AppTypography.bodyMd.copyWith(color: AppColors.textSecondary),
                ),
              ],
            ],
          ),
        ),
        if (isUpcoming)
          TextButton.icon(
            onPressed: onAction,
            icon: const Icon(Symbols.tune, size: 18),
            style: TextButton.styleFrom(foregroundColor: AppColors.accent),
            label: const Text('Settings'),
          )
        else
          Material(
            color: AppColors.surface,
            shape: RoundedRectangleBorder(
              borderRadius: AppRadii.full,
              side: const BorderSide(color: AppColors.dividerSubtle),
            ),
            child: InkWell(
              onTap: onAction,
              borderRadius: AppRadii.full,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: 10),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Symbols.add, size: 18),
                    const SizedBox(width: 6),
                    Text('Add', style: AppTypography.labelLg.copyWith(fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _SegmentedHorizon extends StatelessWidget {
  const _SegmentedHorizon({required this.horizon, required this.onChanged});
  final PlanHorizon horizon;
  final ValueChanged<PlanHorizon> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: const BoxDecoration(color: AppColors.surfaceElevated, borderRadius: AppRadii.md),
      child: Row(
        children: [
          for (final h in PlanHorizon.values)
            Expanded(
              child: Semantics(
                selected: horizon == h,
                button: true,
                child: InkWell(
                  onTap: () => onChanged(h),
                  borderRadius: AppRadii.sm,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    decoration: BoxDecoration(
                      color: horizon == h ? AppColors.surface : Colors.transparent,
                      borderRadius: AppRadii.sm,
                      boxShadow: horizon == h ? AppElevation.level2 : null,
                    ),
                    child: Text(
                      h.label,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.labelLg.copyWith(
                        fontWeight: horizon == h ? FontWeight.w600 : FontWeight.w500,
                        color: horizon == h ? AppColors.textPrimary : AppColors.textSecondary,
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

class _UpcomingSummaryCard extends StatelessWidget {
  const _UpcomingSummaryCard({required this.plan, required this.onOpenRoadmap});
  final WeekPlan plan;
  final VoidCallback onOpenRoadmap;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadii.lg,
        border: Border.all(color: AppColors.dividerSubtle),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(AppSpacing.lg),
            color: AppColors.surfaceElevated.withValues(alpha: 0.55),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Symbols.view_week, size: 18, color: AppColors.textSecondary),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text('This week summary', style: AppTypography.labelLg.copyWith(fontWeight: FontWeight.w600)),
                    ),
                    Text(
                      '${plan.sessionCount} planned sessions',
                      style: AppTypography.labelLg.copyWith(fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: AppSpacing.md,
                  runSpacing: AppSpacing.xs,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Symbols.schedule, size: 15, color: AppColors.textSecondary),
                        const SizedBox(width: 4),
                        Text(
                          '${formatDuration(plan.plannedTime)} planned work',
                          style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Symbols.flag, size: 15, color: AppColors.textSecondary),
                        const SizedBox(width: 4),
                        Text(
                          '${plan.activeGoals} active goals',
                          style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (plan.roadmapTitle != null)
            InkWell(
              onTap: onOpenRoadmap,
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(color: AppColors.success, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(plan.roadmapTitle!, style: AppTypography.labelLg.copyWith(fontWeight: FontWeight.w600)),
                          if (plan.roadmapMeta != null)
                            Text(
                              plan.roadmapMeta!,
                              style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary),
                            ),
                        ],
                      ),
                    ),
                    const Icon(Symbols.chevron_right, size: 20, color: AppColors.textSecondary),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _DaySection extends StatelessWidget {
  const _DaySection({
    required this.day,
    required this.isToday,
    required this.isTomorrow,
    required this.upcomingStyle,
    required this.onBlockTap,
    required this.onBlockMore,
    required this.onQuickReschedule,
  });

  final DayPlan day;
  final bool isToday;
  final bool isTomorrow;
  final bool upcomingStyle;
  final ValueChanged<ScheduleBlock> onBlockTap;
  final ValueChanged<ScheduleBlock> onBlockMore;
  final ValueChanged<ScheduleBlock> onQuickReschedule;

  @override
  Widget build(BuildContext context) {
    final sessions = day.sessions.length;
    final remaining = sessions - day.completedSessions;
    final summary = isToday && !upcomingStyle
        ? 'Today · $sessions ${sessions == 1 ? 'session' : 'sessions'} ($remaining remaining)'
        : '$sessions ${sessions == 1 ? 'session' : 'sessions'} · ${formatDuration(day.plannedTime)}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xs,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    DateFormat(upcomingStyle ? 'EEEE, MMM d' : 'EEEE · MMM d').format(day.date),
                    style: AppTypography.headlineMd.copyWith(fontSize: 19),
                  ),
                ),
                if (isToday && !upcomingStyle) ...[
                  const SizedBox(width: AppSpacing.sm),
                  Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(color: AppColors.accent, shape: BoxShape.circle),
                  ),
                ] else if (upcomingStyle && isTomorrow) ...[
                  const SizedBox(width: AppSpacing.sm),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: const BoxDecoration(color: AppColors.accentSubtle, borderRadius: AppRadii.full),
                    child: Text('Tomorrow', style: AppTypography.labelSm.copyWith(color: AppColors.accent)),
                  ),
                ],
              ],
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: const BoxDecoration(color: AppColors.surfaceElevated, borderRadius: AppRadii.full),
              child: Text(summary, style: AppTypography.labelMd.copyWith(color: AppColors.textSecondary)),
            ),
          ],
        ),
        if (day.milestone != null) ...[
          const SizedBox(height: AppSpacing.md),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.accentWash,
              borderRadius: AppRadii.md,
              border: Border.all(color: AppColors.dividerSubtle),
            ),
            child: Row(
              children: [
                const Icon(Symbols.flag, size: 16, color: AppColors.accent),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    day.milestone!,
                    style: AppTypography.labelLg.copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        if (day.blocks.isEmpty)
          Container(
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: AppRadii.lg,
              border: Border.all(color: AppColors.dividerSubtle),
            ),
            child: Text(
              'No sessions scheduled for this day.',
              style: AppTypography.bodyMd.copyWith(color: AppColors.textSecondary),
            ),
          )
        else if (!upcomingStyle)
          DayTimeline(day: day, onBlockTap: onBlockTap, onBlockMore: onBlockMore)
        else
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, b) in day.blocks.indexed) ...[
                if (i > 0) const SizedBox(height: AppSpacing.md),
                if (b.kind != BlockKind.session || b.status == BlockStatus.missed)
                  ScheduleBlockCard(block: b)
                else
                  _UpcomingActionBlock(
                    block: b,
                    onAdjust: () => onQuickReschedule(b),
                    onOpenDetail: () => onBlockTap(b),
                  ),
              ],
            ],
          ),
      ],
    );
  }
}

class _UpcomingActionBlock extends StatelessWidget {
  const _UpcomingActionBlock({
    required this.block,
    required this.onAdjust,
    required this.onOpenDetail,
  });

  final ScheduleBlock block;
  final VoidCallback onAdjust;
  final VoidCallback onOpenDetail;

  @override
  Widget build(BuildContext context) {
    final time = '${formatTimeRange(block.start, block.end)} (${formatDuration(block.duration)})';
    final statusPill = block.tag ?? 'Scheduled';
    final isAdapted = block.isRescheduled || statusPill == 'Target: Nov 30';

    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadii.lg,
        border: Border.all(color: AppColors.dividerSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  time,
                  style: AppTypography.labelLg.copyWith(color: AppColors.accent, fontWeight: FontWeight.w500),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(
                  color: isAdapted ? AppColors.accentSubtle : AppColors.surfaceElevated,
                  borderRadius: AppRadii.full,
                ),
                child: Text(
                  statusPill,
                  style: AppTypography.labelMd.copyWith(color: isAdapted ? AppColors.accent : AppColors.textSecondary),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(block.title, style: AppTypography.bodyLg.copyWith(fontSize: 17, fontWeight: FontWeight.w600)),
          if (block.context != null) ...[
            const SizedBox(height: 4),
            Text(block.context!, style: AppTypography.bodyMd.copyWith(color: AppColors.textSecondary)),
          ],
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              if (block.resource != null)
                Expanded(
                  child: Row(
                    children: [
                      const Icon(Symbols.menu_book, size: 15, color: AppColors.textSecondary),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          block.resource!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary),
                        ),
                      ),
                    ],
                  ),
                )
              else
                const Spacer(),
              TextButton(
                onPressed: onAdjust,
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.textSecondary,
                  minimumSize: const Size(48, 36),
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                ),
                child: Text(block.isRescheduled ? 'Adjust' : 'Move'),
              ),
              const SizedBox(width: AppSpacing.xs),
              OutlinedButton(
                onPressed: onOpenDetail,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 36),
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                  foregroundColor: AppColors.accent,
                  backgroundColor: AppColors.surfaceElevated.withValues(alpha: 0.6),
                  side: BorderSide.none,
                  shape: const RoundedRectangleBorder(borderRadius: AppRadii.sm),
                ),
                child: const Text('Open detail'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PlanSkeleton extends StatelessWidget {
  const _PlanSkeleton();

  @override
  Widget build(BuildContext context) {
    Widget box(double h) => Container(
      height: h,
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      decoration: BoxDecoration(color: AppColors.surfaceElevated.withValues(alpha: 0.6), borderRadius: AppRadii.lg),
    );
    return Column(children: [box(62), box(76), box(110), box(110)]);
  }
}

class _PlanError extends StatelessWidget {
  const _PlanError({required this.onRetry});
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxl),
      child: Column(
        children: [
          Text('Couldn’t load your plan', style: AppTypography.headlineSm),
          const SizedBox(height: AppSpacing.xs),
          Text('Your data is safe. Try again.', style: AppTypography.bodyLg.copyWith(color: AppColors.textSecondary)),
          const SizedBox(height: AppSpacing.lg),
          OutlinedButton(onPressed: onRetry, child: const Text('Retry')),
        ],
      ),
    );
  }
}

/// S21 "This week": the week's targets per goal with progress computed from completed work. Hidden when none are set.
class _WeeklyTargetsCard extends ConsumerWidget {
  const _WeeklyTargetsCard({required this.weekStart});
  final DateTime weekStart;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final targets = ref.watch(weeklyTargetsProvider(weekStart)).value ?? const <WeeklyTarget>[];
    if (targets.isEmpty) return const SizedBox.shrink();
    final goals = {for (final g in ref.watch(goalsProvider).value ?? const <GoalItem>[]) g.id: g};
    final met = targets.where((t) => t.percent >= 100).length;

    return Container(
      margin: const EdgeInsets.only(top: AppSpacing.lg),
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadii.lg,
        border: Border.all(color: AppColors.dividerSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Symbols.flag_check, size: 18, color: AppColors.textSecondary),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text('Weekly targets', style: AppTypography.labelLg.copyWith(fontWeight: FontWeight.w600)),
              ),
              Text(
                '$met of ${targets.length} met',
                style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary),
              ),
            ],
          ),
          for (final t in targets) ...[
            const SizedBox(height: AppSpacing.md),
            InkWell(
              onTap: () => context.go(AppRoutes.goalDetailPath(t.goalId)),
              borderRadius: AppRadii.sm,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          goals[t.goalId]?.shortTitle ?? 'Goal',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.bodyMd,
                        ),
                      ),
                      Text(t.summary, style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: AppRadii.full,
                    child: LinearProgressIndicator(
                      value: t.percent / 100,
                      minHeight: 4,
                      color: t.percent >= 100 ? AppColors.success : AppColors.accent,
                      backgroundColor: AppColors.surfaceElevated,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
