import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';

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
import '../../../../shared/widgets/not_yet_available.dart';
import '../../../plan/data/plan_repository.dart';
import '../../../plan/domain/plan_models.dart';
import '../../../plan/presentation/widgets/schedule_block_card.dart';

/// S12 & S20 — the home screen: what matters now, what's next, what changed.
class TodayScreen extends ConsumerStatefulWidget {
  const TodayScreen({super.key, this.changed = false});

  final bool changed;

  @override
  ConsumerState<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends ConsumerState<TodayScreen> {
  bool _changeDismissed = false;
  bool _adjustmentsExpanded = false;

  @override
  Widget build(BuildContext context) {
    final plan = ref.watch(todayPlanProvider);
    final showAdaptive = widget.changed;
    // shortcut: Wave 2 quick-add sheet isn't built yet.
    void notYet(String what) => showNotYetAvailable(context, what);

    return Scaffold(
      appBar: const WorkspaceRootAppBar(tab: WorkspaceTab.today),
      body: RefreshIndicator(
        color: AppColors.accent,
        onRefresh: () async {
          await ref.read(syncControllerProvider.notifier).flush(forceRetryFailed: true);
          return ref.refresh(todayPlanProvider.future);
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, AppSpacing.sm, AppSpacing.gutter, 96),
          children: [
            if (showAdaptive)
              _AdaptiveHeader(onReset: () => context.go(AppRoutes.today))
            else
              _Greeting(onAdd: () => notYet('Quick add')),
            const SizedBox(height: 20),
            ...plan.when(
              loading: () => const [_Skeleton()],
              error: (_, _) => [_LoadError(onRetry: () => ref.invalidate(todayPlanProvider))],
              data: (p) => [
                if (showAdaptive) ...[
                  _AdaptiveUpdateCard(
                    headline: p.adaptiveHeadline ?? 'Plan adapted to your schedule',
                    body: p.adaptiveBody ??
                        (p.change ??
                            'No recent schedule changes yet. Any missed, partial, or moved sessions will explain their adjustments here.'),
                    adjustments: p.adjustments,
                    expanded: _adjustmentsExpanded,
                    onToggle: () => setState(() => _adjustmentsExpanded = !_adjustmentsExpanded),
                  ),
                ] else ...[
                  _DaySummary(day: p.today),
                  if (p.change != null && !_changeDismissed) ...[
                    const SizedBox(height: AppSpacing.lg),
                    AdaptiveBanner(
                      lead: 'Plan updated',
                      reason: p.change!,
                      actionLabel: 'Details',
                      onAction: () => context.go('${AppRoutes.today}?changed=1'),
                      onDismiss: () => setState(() => _changeDismissed = true),
                    ),
                  ],
                ],
                if (p.today.current case final now?) ...[
                  const SizedBox(height: AppSpacing.lg),
                  _NowCard(
                    block: now,
                    eyebrowPrefix: showAdaptive ? 'UP NEXT' : 'NOW',
                    pillLabel: showAdaptive ? 'Autonomous' : 'Focused',
                    onStart: () => context.push(
                      AppRoutes.taskDetailPath(
                        now.taskId ?? now.id ?? 'task-bst-delete',
                        branchPrefix: AppRoutes.today,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.xl),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        showAdaptive ? 'Today’s Timeline' : 'Today’s Schedule',
                        style: AppTypography.headlineMd,
                      ),
                    ),
                    if (showAdaptive)
                      Text(
                        '${formatDuration(p.today.plannedTime)} planned study',
                        style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary),
                      )
                    else
                      _Chip(
                        icon: Symbols.edit_calendar,
                        label: 'Something changed?',
                        onTap: () => context.go('${AppRoutes.today}?changed=1'),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                if (p.today.blocks.isEmpty)
                  Text(
                    'Nothing planned today. Enjoy the open time.',
                    style: AppTypography.bodyLg.copyWith(color: AppColors.textSecondary),
                  )
                else
                  DayTimeline(
                    day: p.today,
                    showRail: showAdaptive,
                    onBlockTap: (b) {
                      if (b.kind == BlockKind.fixed) return;
                      context.push(
                        AppRoutes.taskDetailPath(b.taskId ?? b.id ?? 'task-bst-delete', branchPrefix: AppRoutes.today),
                      );
                    },
                  ),
                if (showAdaptive && p.adjustments.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.xl),
                  Text('Adapted Today', style: AppTypography.headlineMd),
                  const SizedBox(height: AppSpacing.md),
                  _AdaptedTodayList(adjustments: p.adjustments.take(2).toList()),
                  const SizedBox(height: AppSpacing.lg),
                  _ContinuingTomorrowCard(
                    day: p.tomorrow,
                    onViewSchedule: () => context.go('${AppRoutes.plan}?horizon=upcoming'),
                  ),
                ] else ...[
                  const SizedBox(height: AppSpacing.lg),
                  _TomorrowCard(
                    day: p.tomorrow,
                    onViewSchedule: () => context.go('${AppRoutes.plan}?horizon=upcoming'),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Greeting extends StatelessWidget {
  const _Greeting({required this.onAdd});
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(greetingFor(now), style: AppTypography.bodyLg.copyWith(color: AppColors.textSecondary)),
              Text('Today', style: AppTypography.headlineLg),
              Text(
                DateFormat.MMMMEEEEd().format(now),
                style: AppTypography.bodyLg.copyWith(fontSize: 17, color: AppColors.textSecondary),
              ),
            ],
          ),
        ),
        Material(
          color: AppColors.surface,
          borderRadius: AppRadii.md,
          elevation: 1,
          shadowColor: AppColors.shadow.withValues(alpha: 0.4),
          child: IconButton(onPressed: onAdd, tooltip: 'Add', icon: const Icon(Symbols.add, size: 26)),
        ),
      ],
    );
  }
}

class _DaySummary extends StatelessWidget {
  const _DaySummary({required this.day});
  final DayPlan day;

  @override
  Widget build(BuildContext context) {
    final total = day.sessions.length;
    final done = day.completedSessions;
    return _Card(
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '$total planned ${total == 1 ? 'session' : 'sessions'} · ${formatDuration(day.plannedTime)}',
                  style: AppTypography.labelLg.copyWith(fontSize: 15),
                ),
              ),
              Text('$done of $total completed', style: AppTypography.labelLg.copyWith(fontSize: 15)),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          ClipRRect(
            borderRadius: AppRadii.full,
            child: LinearProgressIndicator(
              value: total == 0 ? 0 : done / total,
              minHeight: 6,
              color: AppColors.accent,
              backgroundColor: AppColors.surfaceElevated,
              semanticsLabel: 'Sessions completed',
            ),
          ),
        ],
      ),
    );
  }
}

class _NowCard extends StatelessWidget {
  const _NowCard({
    required this.block,
    required this.onStart,
    this.eyebrowPrefix = 'NOW',
    this.pillLabel = 'Focused',
  });
  final ScheduleBlock block;
  final VoidCallback onStart;
  final String eyebrowPrefix;
  final String pillLabel;

  @override
  Widget build(BuildContext context) {
    final time = '${formatTimeRange(block.start, block.end)} (${formatDuration(block.duration)})'.toUpperCase();
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: AppColors.surface, borderRadius: AppRadii.lg, boxShadow: AppElevation.level2),
      child: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, AppSpacing.lg, AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: const BoxDecoration(color: AppColors.accent, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        '$eyebrowPrefix · $time',
                        style: AppTypography.labelLg.copyWith(color: AppColors.accent, letterSpacing: 0.6),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                      decoration: const BoxDecoration(color: AppColors.surfaceElevated, borderRadius: AppRadii.full),
                      child: Text(pillLabel, style: AppTypography.labelMd),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Text(block.title, style: AppTypography.headlineMd.copyWith(fontSize: 23)),
                if (block.context != null) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(block.context!, style: AppTypography.bodyLg.copyWith(color: AppColors.textSecondary)),
                ],
                if (block.resource != null) ...[
                  const SizedBox(height: AppSpacing.md),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 6),
                    decoration: const BoxDecoration(color: AppColors.surfaceElevated, borderRadius: AppRadii.sm),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Symbols.menu_book, size: 18, color: AppColors.textSecondary),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            block.resource!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.labelLg,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.md),
                FilledButton.icon(
                  onPressed: onStart,
                  icon: const Icon(Symbols.play_arrow, size: 22, fill: 1),
                  label: const Text('Start session'),
                ),
              ],
            ),
          ),
          const Positioned(left: 0, top: 0, bottom: 0, width: 4, child: ColoredBox(color: AppColors.accent)),
        ],
      ),
    );
  }
}

class _TomorrowCard extends StatelessWidget {
  const _TomorrowCard({required this.day, required this.onViewSchedule});
  final DayPlan day;
  final VoidCallback onViewSchedule;

  @override
  Widget build(BuildContext context) {
    final n = day.sessions.length;
    return _Card(
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'TOMORROW · ${DateFormat('EEEE, MMM d').format(day.date).toUpperCase()}',
                  style: AppTypography.labelMd.copyWith(color: AppColors.textSecondary, letterSpacing: 0.8),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  '$n ${n == 1 ? 'session' : 'sessions'} · ${formatDuration(day.plannedTime)} planned',
                  style: AppTypography.bodyLg.copyWith(fontSize: 17, fontWeight: FontWeight.w500),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: onViewSchedule,
            style: TextButton.styleFrom(foregroundColor: AppColors.accent),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [Text('View schedule'), SizedBox(width: 4), Icon(Symbols.arrow_forward, size: 18)],
            ),
          ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surfaceElevated,
      borderRadius: AppRadii.full,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadii.full,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 18, color: AppColors.textSecondary),
              const SizedBox(width: 6),
              Text(label, style: AppTypography.labelLg),
            ],
          ),
        ),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(AppSpacing.lg),
    decoration: BoxDecoration(color: AppColors.surface, borderRadius: AppRadii.lg, boxShadow: AppElevation.level2),
    child: child,
  );
}

/// Content-shaped placeholders while today's plan loads (DESIGN.md §9.11).
class _Skeleton extends StatelessWidget {
  const _Skeleton();

  @override
  Widget build(BuildContext context) {
    Widget box(double h) => Container(
      height: h,
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      decoration: BoxDecoration(color: AppColors.surfaceElevated.withValues(alpha: 0.6), borderRadius: AppRadii.lg),
    );
    return Semantics(
      label: 'Loading today’s plan',
      child: Column(children: [box(72), box(210), box(88), box(88)]),
    );
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.onRetry});
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxl),
      child: Column(
        children: [
          Text('Couldn’t load today’s plan', style: AppTypography.headlineSm),
          const SizedBox(height: AppSpacing.xs),
          Text('Your data is safe. Try again.', style: AppTypography.bodyLg.copyWith(color: AppColors.textSecondary)),
          const SizedBox(height: AppSpacing.lg),
          OutlinedButton(onPressed: onRetry, child: const Text('Retry')),
        ],
      ),
    );
  }
}

class _AdaptiveHeader extends StatelessWidget {
  const _AdaptiveHeader({required this.onReset});
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xs,
          children: [
            Text(
              DateFormat('EEEE, MMMM d').format(now).toUpperCase(),
              style: AppTypography.labelSm.copyWith(color: AppColors.textSecondary, letterSpacing: 0.9),
            ),
            InkWell(
              onTap: onReset,
              borderRadius: AppRadii.full,
              child: Container(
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
                    Text('Plan updated · Just now', style: AppTypography.labelMd.copyWith(color: AppColors.textPrimary)),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text('Today’s Schedule', style: AppTypography.headlineLg),
      ],
    );
  }
}

class _AdaptiveUpdateCard extends StatelessWidget {
  const _AdaptiveUpdateCard({
    required this.headline,
    required this.body,
    required this.adjustments,
    required this.expanded,
    required this.onToggle,
  });

  final String headline;
  final String body;
  final List<AdaptiveAdjustment> adjustments;
  final bool expanded;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated.withValues(alpha: 0.75),
        borderRadius: AppRadii.lg,
        border: Border.all(color: AppColors.dividerSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Symbols.sync_alt, size: 16, color: AppColors.accent),
              const SizedBox(width: 6),
              Text(
                'ADAPTIVE UPDATE',
                style: AppTypography.labelSm.copyWith(color: AppColors.accent, fontWeight: FontWeight.w600),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(headline, style: AppTypography.headlineSm),
          const SizedBox(height: AppSpacing.xs),
          Text(body, style: AppTypography.bodyMd.copyWith(color: AppColors.textSecondary, height: 1.45)),
          if (adjustments.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            const Divider(height: 1, color: AppColors.dividerSubtle),
            InkWell(
              onTap: onToggle,
              borderRadius: AppRadii.sm,
              child: Padding(
                padding: const EdgeInsets.only(top: AppSpacing.md, bottom: AppSpacing.xs),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'What changed? (${adjustments.length} adjustments)',
                        style: AppTypography.labelLg.copyWith(color: AppColors.accent, fontWeight: FontWeight.w600),
                      ),
                    ),
                    Icon(
                      expanded ? Symbols.expand_less : Symbols.expand_more,
                      size: 20,
                      color: AppColors.textSecondary,
                    ),
                  ],
                ),
              ),
            ),
            if (expanded) ...[
              const SizedBox(height: AppSpacing.sm),
              for (final (i, adj) in adjustments.indexed) ...[
                if (i > 0) const SizedBox(height: AppSpacing.sm),
                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: const BoxDecoration(color: AppColors.surface, borderRadius: AppRadii.md),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(adj.title, style: AppTypography.labelLg.copyWith(fontWeight: FontWeight.w600)),
                            Text(adj.detail, style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary)),
                          ],
                        ),
                      ),
                      Text(adj.durationLabel, style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary)),
                    ],
                  ),
                ),
              ],
            ],
          ],
        ],
      ),
    );
  }
}

class _AdaptedTodayList extends StatelessWidget {
  const _AdaptedTodayList({required this.adjustments});
  final List<AdaptiveAdjustment> adjustments;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (final (i, adj) in adjustments.indexed) ...[
          if (i > 0) const SizedBox(height: AppSpacing.sm),
          Container(
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: AppRadii.lg,
              border: Border.all(color: AppColors.dividerSubtle),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(adj.title, style: AppTypography.labelLg.copyWith(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 2),
                      Text(adj.detail, style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary)),
                    ],
                  ),
                ),
                Text(adj.durationLabel, style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary)),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _ContinuingTomorrowCard extends StatelessWidget {
  const _ContinuingTomorrowCard({required this.day, required this.onViewSchedule});
  final DayPlan day;
  final VoidCallback onViewSchedule;

  @override
  Widget build(BuildContext context) {
    final sessions = day.sessions.toList();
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
              Expanded(child: Text('Continuing Tomorrow', style: AppTypography.headlineSm)),
              Text(
                DateFormat('EEEE, MMM d').format(day.date),
                style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          for (final (i, s) in sessions.indexed) ...[
            if (i > 0) const SizedBox(height: AppSpacing.md),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  DateFormat.Hm().format(s.start),
                  style: AppTypography.labelMd.copyWith(color: AppColors.textSecondary),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(s.title, style: AppTypography.labelLg.copyWith(fontWeight: FontWeight.w600)),
                      Text(
                        '${formatDuration(s.duration)} session',
                        style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          TextButton.icon(
            onPressed: onViewSchedule,
            icon: const Icon(Symbols.arrow_forward, size: 16),
            iconAlignment: IconAlignment.end,
            style: TextButton.styleFrom(foregroundColor: AppColors.accent, padding: EdgeInsets.zero),
            label: const Text('View full schedule in Plan'),
          ),
        ],
      ),
    );
  }
}
