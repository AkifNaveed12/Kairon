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
import '../../../../shared/widgets/async_states.dart';
import '../../../../shared/widgets/kairon_sheet.dart';
import '../../../../shared/widgets/not_yet_available.dart';
import '../../../onboarding/domain/onboarding_models.dart';
import '../../data/goals_repository.dart';
import '../../domain/goal_models.dart';

/// S14 — Goals & Roadmaps hub (DESIGN.md §14 S14).
class GoalsScreen extends ConsumerStatefulWidget {
  const GoalsScreen({super.key});

  @override
  ConsumerState<GoalsScreen> createState() => _GoalsScreenState();
}

class _GoalsScreenState extends ConsumerState<GoalsScreen> {
  GoalStatus _filter = GoalStatus.active;

  void _openNewGoalSheet() {
    var priority = GoalPriority.normal;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => SheetTextControllerScope(
        builder: (sheetCtx, controller) => StatefulBuilder(
          builder: (ctx, setSheetState) => Padding(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.md,
              AppSpacing.lg,
              MediaQuery.viewInsetsOf(ctx).bottom + AppSpacing.xl,
            ),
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
                Text('New goal', style: AppTypography.headlineSm),
                const SizedBox(height: AppSpacing.md),
                TextField(
                  controller: controller,
                  autofocus: true,
                  textInputAction: TextInputAction.done,
                  decoration: const InputDecoration(hintText: 'What do you want to work toward?'),
                ),
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  spacing: AppSpacing.sm,
                  children: [
                    for (final p in GoalPriority.values.reversed)
                      ChoiceChip(
                        label: Text(p.label),
                        selected: priority == p,
                        selectedColor: AppColors.accentSubtle,
                        onSelected: (_) => setSheetState(() => priority = p),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),
                FilledButton(
                  onPressed: () async {
                    if (controller.text.trim().isEmpty) return;
                    final saved = await runGuarded(
                      ctx,
                      () => ref.read(goalsProvider.notifier).addGoal(title: controller.text, priority: priority),
                    );
                    if (saved && sheetCtx.mounted) Navigator.pop(sheetCtx);
                  },
                  child: const Text('Add goal'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(goalsProvider);
    final ready = async.hasValue;
    final goals = async.value ?? const <GoalItem>[];
    final active = goals.where((g) => g.status == GoalStatus.active).toList();
    final planned = goals.where((g) => g.status == GoalStatus.planned).toList();
    final completed = goals.where((g) => g.status == GoalStatus.completed).toList();
    final weeklySessions = active.fold(0, (sum, g) => sum + g.sessionsThisWeek);

    return Scaffold(
      appBar: const WorkspaceRootAppBar(tab: WorkspaceTab.goals),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, AppSpacing.sm, AppSpacing.gutter, 96),
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'ACTIVE HORIZONS & ROADMAPS',
                      style: AppTypography.labelSm.copyWith(color: AppColors.textSecondary, letterSpacing: 1.1),
                    ),
                    const SizedBox(height: 2),
                    Text('Goals', style: AppTypography.headlineLg),
                    const SizedBox(height: 2),
                    Text(
                      'What you’re working toward.',
                      style: AppTypography.bodyMd.copyWith(color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
              Material(
                color: AppColors.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: AppRadii.full,
                  side: const BorderSide(color: AppColors.dividerSubtle),
                ),
                child: InkWell(
                  onTap: _openNewGoalSheet,
                  borderRadius: AppRadii.full,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: 10),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Symbols.add, size: 18),
                        const SizedBox(width: 6),
                        Text('New goal', style: AppTypography.labelLg.copyWith(fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          Wrap(
            spacing: AppSpacing.sm,
            children: [
              _FilterPill(
                label: 'Active',
                count: active.length,
                selected: _filter == GoalStatus.active,
                onTap: () => setState(() => _filter = GoalStatus.active),
              ),
              _FilterPill(
                label: 'Planned',
                count: planned.length,
                selected: _filter == GoalStatus.planned,
                onTap: () => setState(() => _filter = GoalStatus.planned),
              ),
              _FilterPill(
                label: 'Completed',
                count: completed.length,
                selected: _filter == GoalStatus.completed,
                onTap: () => setState(() => _filter = GoalStatus.completed),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          Container(
            padding: const EdgeInsets.all(AppSpacing.lg),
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
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: '$weeklySessions sessions scheduled this week',
                          style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                        ),
                        TextSpan(
                          text:
                              ' across ${active.length} active ${active.length == 1 ? 'goal' : 'goals'}. '
                              'Kairon adapts roadmap pacing to your timetable.',
                        ),
                      ],
                    ),
                    style: AppTypography.bodyMd.copyWith(color: AppColors.textSecondary, height: 1.45),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          if (!ready)
            async.hasError
                ? LoadError(what: 'your goals', onRetry: () => ref.invalidate(goalsProvider))
                : const LoadingSkeleton(),
          if (ready && _filter == GoalStatus.active) ...[
            if (active.isEmpty)
              _EmptyGoals(onAction: _openNewGoalSheet)
            else
              for (final g in active) ...[
                _ActiveGoalCard(
                  goal: g,
                  onTap: () => context.push(AppRoutes.goalDetailPath(g.id)),
                  onPause: () =>
                      runGuarded(context, () => ref.read(goalsProvider.notifier).setStatus(g.id, GoalLifecycle.paused)),
                ),
                const SizedBox(height: AppSpacing.lg),
              ],
          ],
          if (ready && (_filter == GoalStatus.active || _filter == GoalStatus.planned)) ...[
            Row(
              children: [
                Expanded(child: Text('Planned', style: AppTypography.headlineSm)),
                Text(
                  '${planned.length} inactive',
                  style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            for (final g in planned) ...[
              _PlannedGoalCard(
                goal: g,
                onActivate: () =>
                    runGuarded(context, () => ref.read(goalsProvider.notifier).setStatus(g.id, GoalLifecycle.active)),
                onTap: () => context.push(AppRoutes.goalDetailPath(g.id)),
              ),
              const SizedBox(height: AppSpacing.lg),
            ],
          ],
          if (ready && (_filter == GoalStatus.active || _filter == GoalStatus.completed)) ...[
            Row(
              children: [
                Expanded(child: Text('Completed', style: AppTypography.headlineSm)),
                TextButton(
                  // shortcut: Completed archive view is Wave 2.
                  onPressed: () => showNotYetAvailable(context, 'Goal archive'),
                  style: TextButton.styleFrom(foregroundColor: AppColors.accent),
                  child: const Text('View archive'),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            for (final g in completed) ...[
              _CompletedGoalRow(goal: g, onTap: () => context.push(AppRoutes.goalDetailPath(g.id))),
              const SizedBox(height: AppSpacing.sm),
            ],
          ],
          const SizedBox(height: AppSpacing.md),
          Text(
            'Tap any goal to inspect stages, resources, and roadmap milestones.',
            textAlign: TextAlign.center,
            style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({required this.label, required this.count, required this.selected, required this.onTap});

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? AppColors.surface : AppColors.surfaceElevated,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadii.full,
          side: BorderSide(color: selected ? AppColors.dividerSubtle : Colors.transparent),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: AppRadii.full,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 7),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: AppTypography.labelLg.copyWith(
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    color: selected ? AppColors.textPrimary : AppColors.textSecondary,
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                  decoration: BoxDecoration(
                    color: selected ? AppColors.surfaceElevated : AppColors.surface.withValues(alpha: 0.7),
                    borderRadius: AppRadii.full,
                  ),
                  child: Text('$count', style: AppTypography.labelSm),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ActiveGoalCard extends StatelessWidget {
  const _ActiveGoalCard({required this.goal, required this.onTap, required this.onPause});

  final GoalItem goal;
  final VoidCallback onTap;
  final VoidCallback onPause;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadii.lg,
        side: const BorderSide(color: AppColors.dividerSubtle),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: const BoxDecoration(color: AppColors.accentSubtle, borderRadius: AppRadii.full),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: const BoxDecoration(color: AppColors.accent, shape: BoxShape.circle),
                        ),
                        const SizedBox(width: 6),
                        Text('Active', style: AppTypography.labelMd.copyWith(color: AppColors.accent)),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      '${goal.priorityLabel} · ${goal.targetLabel}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary),
                    ),
                  ),
                  PopupMenuButton<String>(
                    tooltip: 'Goal options',
                    icon: const Icon(Symbols.more_horiz, size: 20, color: AppColors.textSecondary),
                    onSelected: (v) => v == 'pause' ? onPause() : onTap(),
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'open', child: Text('Open roadmap')),
                      PopupMenuItem(value: 'pause', child: Text('Move to planned')),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(goal.title, style: AppTypography.headlineMd),
              const SizedBox(height: AppSpacing.xs),
              Text(
                goal.description,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.bodyMd.copyWith(color: AppColors.textSecondary, height: 1.45),
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Roadmap: ${goal.roadmapTitle}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Text(
                    '${goal.completedSteps} of ${goal.totalSteps} steps (${goal.percent}%)',
                    style: AppTypography.labelMd.copyWith(fontWeight: FontWeight.w600),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: AppRadii.full,
                child: LinearProgressIndicator(
                  value: goal.totalSteps == 0 ? 0 : goal.completedSteps / goal.totalSteps,
                  minHeight: 5,
                  color: AppColors.accent,
                  backgroundColor: AppColors.surfaceElevated,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: const BoxDecoration(color: AppColors.canvas, borderRadius: AppRadii.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Symbols.flag, size: 14, color: AppColors.accent),
                        const SizedBox(width: 6),
                        Text(
                          'NEXT STEP',
                          style: AppTypography.labelSm.copyWith(color: AppColors.accent, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(goal.nextStepTitle, style: AppTypography.labelLg.copyWith(fontWeight: FontWeight.w600)),
                    const SizedBox(height: 2),
                    Text(goal.nextStepStage, style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary)),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  const Icon(Symbols.calendar_today, size: 16, color: AppColors.accent),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      '${goal.sessionsThisWeek} sessions scheduled this week (${formatDuration(goal.plannedThisWeek)})',
                      style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary),
                    ),
                  ),
                  const Icon(Symbols.chevron_right, size: 20, color: AppColors.textSecondary),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PlannedGoalCard extends StatelessWidget {
  const _PlannedGoalCard({required this.goal, required this.onActivate, required this.onTap});

  final GoalItem goal;
  final VoidCallback onActivate;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadii.lg,
        side: const BorderSide(color: AppColors.dividerSubtle),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onActivate,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Planned · ${goal.targetLabel}',
                      style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary),
                    ),
                  ),
                  IconButton(
                    onPressed: onTap,
                    tooltip: 'Inspect goal',
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Symbols.more_horiz, size: 20, color: AppColors.textSecondary),
                  ),
                ],
              ),
              Text(goal.title, style: AppTypography.headlineSm),
              const SizedBox(height: 2),
              Text(
                'Roadmap: ${goal.roadmapTitle} · ${goal.completedSteps} of ${goal.totalSteps} steps',
                style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary),
              ),
              const SizedBox(height: AppSpacing.md),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 10),
                decoration: const BoxDecoration(color: AppColors.canvas, borderRadius: AppRadii.md),
                child: Row(
                  children: [
                    const Icon(Symbols.arrow_forward, size: 16, color: AppColors.textSecondary),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        'Next: ${goal.nextStepTitle}',
                        style: AppTypography.bodyMd.copyWith(color: AppColors.textPrimary),
                      ),
                    ),
                  ],
                ),
              ),
              if (goal.queuedHint != null) ...[
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    const Icon(Symbols.event_available, size: 16, color: AppColors.accent),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        goal.queuedHint!,
                        style: AppTypography.bodySm.copyWith(color: AppColors.accent, fontWeight: FontWeight.w500),
                      ),
                    ),
                    const Icon(Symbols.chevron_right, size: 18, color: AppColors.textSecondary),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _CompletedGoalRow extends StatelessWidget {
  const _CompletedGoalRow({required this.goal, required this.onTap});
  final GoalItem goal;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadii.lg,
        side: const BorderSide(color: AppColors.dividerSubtle),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: const BoxDecoration(color: AppColors.successSubtle, shape: BoxShape.circle),
                child: const Icon(Symbols.check_circle, size: 20, color: AppColors.success, fill: 1),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(goal.title, style: AppTypography.labelLg.copyWith(fontWeight: FontWeight.w600)),
                    Text(
                      goal.completedDateLabel ?? '${goal.totalSteps} of ${goal.totalSteps} steps',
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
    );
  }
}

class _EmptyGoals extends StatelessWidget {
  const _EmptyGoals({required this.onAction});
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.xl),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadii.lg,
        border: Border.all(color: AppColors.dividerSubtle),
      ),
      child: Column(
        children: [
          const Icon(Symbols.adjust, size: 32, color: AppColors.textSecondary),
          const SizedBox(height: AppSpacing.md),
          Text('No active goals yet', style: AppTypography.headlineSm),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Add a goal or activate a planned goal to pace sessions into your week.',
            textAlign: TextAlign.center,
            style: AppTypography.bodyMd.copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: AppSpacing.lg),
          FilledButton(onPressed: onAction, child: const Text('Add goal')),
        ],
      ),
    );
  }
}
