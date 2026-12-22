import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../app/workspace_shell.dart';
import '../../../../core/routing/app_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utilities/date_time_utils.dart';
import '../../../../shared/widgets/adaptive_banner.dart';
import '../../../../shared/widgets/async_states.dart';
import '../widgets/edit_goal_sheet.dart';
import '../../../../shared/widgets/resource_item_tile.dart';
import '../../data/goals_repository.dart';
import '../../domain/goal_models.dart';
import '../widgets/goal_unavailable.dart';
import '../widgets/step_sheet.dart';
import '../widgets/weekly_target_sheet.dart';
import '../../data/weekly_targets_repository.dart';
import '../../../resources/presentation/link_sheet.dart';
import '../../../resources/presentation/resource_import_sheet.dart';
import '../../../roadmaps/presentation/roadmap_proposal_sheet.dart';
import '../../../resources/presentation/youtube_sheet.dart';
import '../../../../shared/widgets/open_link.dart';

/// AI roadmap from text, voice, a PDF/image or a link. A goal shows one roadmap, so the new one replaces the old.
Future<void> _generateRoadmap(BuildContext context, WidgetRef ref, GoalItem goal) async {
  final applied = await showRoadmapProposalSheet(context, goalId: goal.id, goalTitle: goal.title);
  if (applied == null || !context.mounted) return;
  final old = goal.roadmapId;
  if (old != null && old != applied.roadmapId) {
    await runGuarded(context, () => ref.read(goalsRepositoryProvider).deleteRoadmap(old));
  }
  ref.invalidate(goalsProvider);
}

/// S15 — Goal detail & Roadmap progression (DESIGN.md §14 S15).
class GoalDetailScreen extends ConsumerWidget {
  const GoalDetailScreen({super.key, required this.goalId});

  final String goalId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final goals = ref.watch(goalsProvider);
    final goal = goals.value?.where((g) => g.id == goalId).firstOrNull;
    if (goal == null) return GoalUnavailable(goals: goals);
    final notifier = ref.read(goalsProvider.notifier);

    return Scaffold(
      appBar: WorkspaceDetailAppBar(
        breadcrumb: 'Roadmaps',
        menuItems: [
          PopupMenuItem(
            value: () => showEditGoalSheet(context, goal),
            child: const Text('Edit goal'),
          ),
          PopupMenuItem(
            value: () => runGuarded(
              context,
              () => notifier.setStatus(
                goal.id,
                goal.status == GoalStatus.active ? GoalLifecycle.paused : GoalLifecycle.active,
              ),
            ),
            child: Text(goal.status == GoalStatus.active ? 'Pause goal' : 'Resume goal'),
          ),
          PopupMenuItem(
            value: () async {
              final router = GoRouter.of(context);
              if (await runGuarded(context, () => notifier.setStatus(goal.id, GoalLifecycle.archived))) router.pop();
            },
            child: const Text('Archive goal'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, AppSpacing.sm, AppSpacing.gutter, 96),
        children: [
          _HeaderCard(goal: goal),
          if (goal.adaptiveNote != null) ...[
            const SizedBox(height: AppSpacing.md),
            AdaptiveBanner(lead: 'Plan adjusted automatically', reason: goal.adaptiveNote!),
          ],
          const SizedBox(height: AppSpacing.md),
          _ProgressCard(goal: goal),
          const SizedBox(height: AppSpacing.xl),
          Row(
            children: [
              Expanded(child: Text('Roadmap Steps', style: AppTypography.headlineMd)),
              Material(
                color: AppColors.surfaceElevated,
                borderRadius: AppRadii.full,
                child: InkWell(
                  onTap: () => showStepSheet(context, onSave: (input) => notifier.addStep(goal.id, input)),
                  borderRadius: AppRadii.full,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 7),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Symbols.add, size: 16),
                        const SizedBox(width: 4),
                        Text('Add step', style: AppTypography.labelLg.copyWith(fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => _generateRoadmap(context, ref, goal),
              style: TextButton.styleFrom(foregroundColor: AppColors.accent, padding: EdgeInsets.zero),
              icon: const Icon(Symbols.auto_awesome, size: 18),
              label: Text(goal.roadmapId == null ? 'Create roadmap with AI' : 'Replace roadmap with AI'),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          if (goal.steps.isEmpty)
            Container(
              padding: const EdgeInsets.all(AppSpacing.lg),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: AppRadii.lg,
                border: Border.all(color: AppColors.dividerSubtle),
              ),
              child: Text(
                'No roadmap steps drafted yet.',
                style: AppTypography.bodyMd.copyWith(color: AppColors.textSecondary),
              ),
            )
          else
            for (final (i, step) in goal.steps.indexed) ...[
              if (i > 0) const SizedBox(height: AppSpacing.md),
              _RoadmapStepCard(
                step: step,
                onTap: () => context.push(AppRoutes.stepDetailPath(goal.id, step.id)),
                onToggleComplete: () => runGuarded(context, () => notifier.toggleStepComplete(goal.id, step.id)),
              ),
            ],
          ...[
            const SizedBox(height: AppSpacing.xl),
            Row(
              children: [
                Expanded(child: Text('Resources (${goal.resources.length})', style: AppTypography.headlineMd)),
                TextButton(
                  onPressed: () => showLinkSheet(
                    context,
                    onSave: (url, title, type) =>
                        notifier.addResource((title: title, url: url, type: type, goalId: goal.id, stepId: null)),
                  ),
                  style: TextButton.styleFrom(foregroundColor: AppColors.accent),
                  child: const Text('Add link'),
                ),
                IconButton(
                  tooltip: 'Import links or bookmarks',
                  onPressed: () async {
                    final result = await showResourceImportSheet(context, goalId: goal.id);
                    if (result != null) ref.invalidate(goalsProvider);
                  },
                  color: AppColors.accent,
                  icon: const Icon(Symbols.playlist_add),
                ),
                IconButton(
                  tooltip: 'Find on YouTube',
                  onPressed: () => showYouTubeSheet(context, goalId: goal.id),
                  color: AppColors.accent,
                  icon: const Icon(Symbols.smart_display),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            for (final (i, r) in goal.resources.indexed) ...[
              if (i > 0) const SizedBox(height: AppSpacing.sm),
              ResourceItemTile(icon: r.icon, title: r.title, meta: r.meta, onTap: () => openLink(context, r.url)),
            ],
          ],
          if (goal.upcomingWork.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xl),
            Text('Upcoming Work in Your Plan', style: AppTypography.headlineMd),
            const SizedBox(height: AppSpacing.md),
            Container(
              padding: const EdgeInsets.all(AppSpacing.lg),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: AppRadii.lg,
                border: Border.all(color: AppColors.dividerSubtle),
              ),
              child: Column(
                children: [
                  for (final (i, item) in goal.upcomingWork.indexed) ...[
                    if (i > 0) const Divider(height: AppSpacing.xl, color: AppColors.dividerSubtle),
                    InkWell(
                      onTap: () => context.push(AppRoutes.taskDetailPath(item.taskId)),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: 5),
                            child: Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: item.isHighlighted ? AppColors.accent : AppColors.dividerMuted,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.timeLabel,
                                  style: AppTypography.labelMd.copyWith(
                                    color: item.isHighlighted ? AppColors.accent : AppColors.textSecondary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text.rich(
                                  TextSpan(
                                    children: [
                                      TextSpan(text: item.title),
                                      if (item.stepTag != null)
                                        TextSpan(
                                          text: ' (${item.stepTag})',
                                          style: const TextStyle(color: AppColors.accent),
                                        ),
                                    ],
                                  ),
                                  style: AppTypography.bodyMd.copyWith(fontWeight: FontWeight.w500),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => context.go(AppRoutes.plan),
                icon: const Icon(Symbols.arrow_forward, size: 18),
                iconAlignment: IconAlignment.end,
                style: TextButton.styleFrom(foregroundColor: AppColors.accent, padding: EdgeInsets.zero),
                label: const Text('See all scheduled work in Plan'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _HeaderCard extends StatelessWidget {
  const _HeaderCard({required this.goal});
  final GoalItem goal;

  @override
  Widget build(BuildContext context) {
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
              Container(
                width: 7,
                height: 7,
                decoration: const BoxDecoration(color: AppColors.accent, shape: BoxShape.circle),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  '${goal.status.name.toUpperCase()} ROADMAP · ${goal.priorityLabel.toUpperCase()}',
                  style: AppTypography.labelSm.copyWith(color: AppColors.accent, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(goal.title, style: AppTypography.headlineLgMobile),
          const SizedBox(height: AppSpacing.xs),
          Text(goal.description, style: AppTypography.bodyMd.copyWith(color: AppColors.textSecondary, height: 1.45)),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Symbols.calendar_today, size: 16, color: AppColors.accent),
                  const SizedBox(width: 6),
                  Text(goal.targetLabel, style: AppTypography.bodyMd),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 7,
                    height: 7,
                    decoration: const BoxDecoration(color: AppColors.success, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 6),
                  Text('In progress', style: AppTypography.bodyMd.copyWith(color: AppColors.textSecondary)),
                ],
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              const Icon(Symbols.schedule, size: 16, color: AppColors.textSecondary),
              const SizedBox(width: 6),
              Text(
                '${goal.sessionsThisWeek} sessions planned this week',
                style: AppTypography.bodyMd.copyWith(color: AppColors.textSecondary),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ProgressCard extends StatelessWidget {
  const _ProgressCard({required this.goal});
  final GoalItem goal;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadii.lg,
        border: Border.all(color: AppColors.dividerSubtle),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(child: Text('Roadmap\nprogress', style: AppTypography.headlineSm)),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${goal.completedSteps} of ${goal.totalSteps} steps completed',
                    style: AppTypography.labelLg.copyWith(fontWeight: FontWeight.w600),
                  ),
                  Text('(${goal.percent}%)', style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary)),
                ],
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          ClipRRect(
            borderRadius: AppRadii.full,
            child: LinearProgressIndicator(
              value: goal.totalSteps == 0 ? 0 : goal.completedSteps / goal.totalSteps,
              minHeight: 6,
              color: AppColors.accent,
              backgroundColor: AppColors.surfaceElevated,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          const Divider(height: 1, color: AppColors.dividerSubtle),
          _WeeklyPace(goal: goal),
        ],
      ),
    );
  }
}

/// S15 pacing line: this week's target(s) for the goal with computed progress, or a quiet prompt to set one.
class _WeeklyPace extends ConsumerWidget {
  const _WeeklyPace({required this.goal});
  final GoalItem goal;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final week = startOfWeek(DateTime.now());
    final repo = ref.read(weeklyTargetsRepositoryProvider);
    void refresh() => ref.invalidate(weeklyTargetsProvider(week));
    final targets = (ref.watch(weeklyTargetsProvider(week)).value ?? const <WeeklyTarget>[])
        .where((t) => t.goalId == goal.id)
        .toList();

    Widget line({required String text, required String action, required VoidCallback onTap, double? progress}) =>
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.sm),
          child: Row(
            children: [
              const Icon(Symbols.flag_check, size: 18, color: AppColors.textSecondary),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(text, style: AppTypography.bodyMd.copyWith(color: AppColors.textSecondary)),
                    if (progress != null) ...[
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: AppRadii.full,
                        child: LinearProgressIndicator(
                          value: progress,
                          minHeight: 4,
                          color: progress >= 1 ? AppColors.success : AppColors.accent,
                          backgroundColor: AppColors.surfaceElevated,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              TextButton(
                onPressed: onTap,
                style: TextButton.styleFrom(foregroundColor: AppColors.accent),
                child: Text(action),
              ),
            ],
          ),
        );

    if (targets.isEmpty) {
      return line(
        text: 'No weekly target yet',
        action: 'Set target',
        onTap: () => showWeeklyTargetSheet(
          context,
          onSave: (metric, value) async {
            await repo.create(goalId: goal.id, weekStart: week, metric: metric, value: value);
            refresh();
          },
        ),
      );
    }
    return Column(
      children: [
        for (final t in targets)
          line(
            text: 'This week: ${t.summary}',
            action: 'Edit',
            progress: t.percent / 100,
            onTap: () => showWeeklyTargetSheet(
              context,
              initial: t,
              onSave: (_, value) async {
                await repo.update(t, value);
                refresh();
              },
              onRemove: () async {
                await repo.delete(t.id);
                refresh();
              },
            ),
          ),
      ],
    );
  }
}

class _RoadmapStepCard extends StatelessWidget {
  const _RoadmapStepCard({required this.step, required this.onTap, required this.onToggleComplete});

  final RoadmapStep step;
  final VoidCallback onTap;
  final VoidCallback onToggleComplete;

  @override
  Widget build(BuildContext context) {
    final done = step.status == StepStatus.completed;
    final current = step.status == StepStatus.current;
    final milestone = step.status == StepStatus.milestone;
    final skipped = step.status == StepStatus.skipped;
    final numLabel = step.number.toString().padLeft(2, '0');

    Widget node = switch (step.status) {
      StepStatus.completed => Container(
        width: 28,
        height: 28,
        decoration: const BoxDecoration(color: AppColors.successSubtle, shape: BoxShape.circle),
        child: const Icon(Symbols.check, size: 16, color: AppColors.success),
      ),
      StepStatus.current => Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          color: AppColors.accentWash,
          shape: BoxShape.circle,
          border: Border.all(color: AppColors.accent, width: 1.5),
        ),
        child: Center(
          child: Text(
            numLabel,
            style: AppTypography.labelSm.copyWith(color: AppColors.accent, fontWeight: FontWeight.w700),
          ),
        ),
      ),
      _ => Container(
        width: 28,
        height: 28,
        decoration: const BoxDecoration(color: AppColors.surfaceElevated, shape: BoxShape.circle),
        child: Center(
          child: Text(numLabel, style: AppTypography.labelSm.copyWith(color: AppColors.textSecondary)),
        ),
      ),
    };

    final inner = Padding(
      padding: EdgeInsets.fromLTRB(current ? 18 : AppSpacing.lg, AppSpacing.lg, AppSpacing.lg, AppSpacing.lg),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          node,
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      milestone ? 'MILESTONE' : 'STEP $numLabel',
                      style: AppTypography.labelSm.copyWith(color: AppColors.textSecondary),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    if (current)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: const BoxDecoration(color: AppColors.accent, borderRadius: AppRadii.full),
                        child: Text(
                          'Current Step',
                          style: AppTypography.labelSm.copyWith(color: AppColors.onAccent, fontWeight: FontWeight.w600),
                        ),
                      ),
                    const Spacer(),
                    if (done)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: const BoxDecoration(color: AppColors.successSubtle, borderRadius: AppRadii.full),
                        child: Text('Completed', style: AppTypography.labelSm.copyWith(color: AppColors.success)),
                      )
                    else if (current)
                      const Icon(Symbols.flag, size: 18, color: AppColors.accent)
                    else if (milestone)
                      Text('Future', style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary))
                    else if (skipped)
                      Text('Skipped', style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary))
                    else if (step.sessionsPlannedCount > 0)
                      Text(
                        '${step.sessionsPlannedCount} sessions planned',
                        style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  step.title,
                  style: AppTypography.headlineSm.copyWith(
                    color: done || skipped ? AppColors.textTertiary : AppColors.textPrimary,
                    decoration: done ? TextDecoration.lineThrough : null,
                    decorationColor: AppColors.textTertiary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  step.description,
                  style: AppTypography.bodyMd.copyWith(
                    color: done ? AppColors.textTertiary : AppColors.textSecondary,
                    height: 1.4,
                  ),
                ),
                if (current && step.plannedSummary != null) ...[
                  const SizedBox(height: AppSpacing.md),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 10),
                    decoration: const BoxDecoration(color: AppColors.canvas, borderRadius: AppRadii.md),
                    child: Row(
                      children: [
                        const Icon(Symbols.event, size: 18, color: AppColors.textSecondary),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            'Planned this week · ${step.plannedSummary}',
                            style: AppTypography.labelMd.copyWith(color: AppColors.textPrimary),
                          ),
                        ),
                        Text(
                          'Details →',
                          style: AppTypography.labelLg.copyWith(color: AppColors.accent, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                ],
                if (current) ...[
                  const SizedBox(height: AppSpacing.md),
                  InkWell(
                    onTap: onToggleComplete,
                    borderRadius: AppRadii.sm,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 20,
                            height: 20,
                            margin: const EdgeInsets.only(top: 1),
                            decoration: BoxDecoration(
                              color: AppColors.surface,
                              borderRadius: AppRadii.xs,
                              border: Border.all(color: AppColors.dividerMuted),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Mark step complete',
                                  style: AppTypography.labelLg.copyWith(fontWeight: FontWeight.w600),
                                ),
                                Text(
                                  'Completing this step will automatically advance the roadmap and adjust your sessions.',
                                  style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );

    return Material(
      color: current ? AppColors.accentWash : AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadii.lg,
        side: BorderSide(color: current ? AppColors.accent.withValues(alpha: 0.35) : AppColors.dividerSubtle),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: current
            ? Stack(
                children: [
                  inner,
                  const Positioned(left: 0, top: 0, bottom: 0, width: 4, child: ColoredBox(color: AppColors.accent)),
                ],
              )
            : inner,
      ),
    );
  }
}
