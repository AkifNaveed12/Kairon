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
import '../../../../shared/widgets/checklist_item_card.dart';
import '../../../../shared/widgets/resource_item_tile.dart';
import '../../../plan/presentation/widgets/reschedule_sheet.dart';
import '../../data/goals_repository.dart';
import '../../domain/goal_models.dart';
import '../../../../shared/widgets/async_states.dart';
import '../../../../shared/widgets/kairon_sheet.dart';
import '../widgets/goal_unavailable.dart';
import '../widgets/step_sheet.dart';
import '../../../resources/presentation/link_sheet.dart';
import '../../../../shared/widgets/open_link.dart';

/// S16 — Roadmap step detail & work breakdown (DESIGN.md §14 S16).
class StepDetailScreen extends ConsumerWidget {
  const StepDetailScreen({super.key, required this.goalId, required this.stepId});

  final String goalId;
  final String stepId;

  void _openAddTaskSheet(BuildContext context, WidgetRef ref, GoalItem goal, RoadmapStep step) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => SheetTextControllerScope(
        builder: (sheetCtx, controller) => Padding(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.md,
            AppSpacing.lg,
            MediaQuery.viewInsetsOf(sheetCtx).bottom + AppSpacing.xl,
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
              Text('Add task to Step ${step.number.toString().padLeft(2, '0')}', style: AppTypography.headlineSm),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: controller,
                autofocus: true,
                textInputAction: TextInputAction.done,
                decoration: const InputDecoration(hintText: 'Task title (e.g., Write AVL rotation tests)'),
              ),
              const SizedBox(height: AppSpacing.lg),
              FilledButton(
                onPressed: () async {
                  if (controller.text.trim().isEmpty) return;
                  final ok = await runGuarded(
                    sheetCtx,
                    () => ref.read(goalsProvider.notifier).addTaskToStep(goal.id, step.id, controller.text),
                  );
                  if (ok && sheetCtx.mounted) Navigator.pop(sheetCtx);
                },
                child: const Text('Add task'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Destructive: always behind a confirm dialog (DESIGN.md §9.1). Returns to the roadmap once deleted.
  Future<void> _confirmDelete(BuildContext context, WidgetRef ref, GoalItem goal, RoadmapStep step) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Symbols.delete, color: AppColors.error),
        title: Text('Delete this step?', style: AppTypography.headlineSm),
        content: Text(
          '“${step.title}” and any sub-steps are removed from the roadmap. This can’t be undone.',
          style: AppTypography.bodyMd.copyWith(color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: const Text('Delete step'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final router = GoRouter.of(context);
    if (await runGuarded(context, () => ref.read(goalsProvider.notifier).deleteStep(goal.id, step.id))) router.pop();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final goals = ref.watch(goalsProvider);
    final goal = goals.value?.where((g) => g.id == goalId).firstOrNull;
    if (goal == null) return GoalUnavailable(goals: goals);
    final step =
        goal.steps.where((s) => s.id == stepId).firstOrNull ?? (goal.steps.isNotEmpty ? goal.steps.first : null);

    if (step == null) {
      return Scaffold(
        appBar: WorkspaceDetailAppBar(breadcrumb: goal.shortTitle),
        body: Center(child: Text('Step not found.', style: AppTypography.bodyLg)),
      );
    }

    final totalTasks = step.tasks.length;
    final doneTasks = step.completedTaskCount;
    final pct = totalTasks == 0 ? 0 : ((doneTasks / totalTasks) * 100).round();
    final stepDone = step.status == StepStatus.completed;
    final numLabel = step.number.toString().padLeft(2, '0');
    final totalLabel = goal.totalSteps.toString().padLeft(2, '0');

    return Scaffold(
      appBar: WorkspaceDetailAppBar(
        breadcrumb: goal.shortTitle,
        menuItems: [
          PopupMenuItem(
            value: () => showStepSheet(
              context,
              initial: step,
              onSave: (input) => ref.read(goalsProvider.notifier).updateStep(goal.id, step.id, input),
            ),
            child: const Text('Edit step'),
          ),
          PopupMenuItem(
            value: () => showHorizonRescheduleSheet(
              context,
              ref,
              title: 'Reschedule step tasks',
              intro: 'Rebalance all unlocked tasks in this step across open slots.',
            ),
            child: const Text('Reschedule all'),
          ),
          PopupMenuItem(
            value: () => runGuarded(context, () => ref.read(goalsProvider.notifier).skipStep(goal.id, step.id)),
            child: const Text('Skip step'),
          ),
          PopupMenuItem(
            value: () => _confirmDelete(context, ref, goal, step),
            child: Text('Delete step', style: TextStyle(color: AppColors.error)),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, AppSpacing.sm, AppSpacing.gutter, 96),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'STEP $numLabel OF $totalLabel · ${stepDone ? 'COMPLETED' : 'IN PROGRESS'}',
                  style: AppTypography.labelSm.copyWith(color: AppColors.textSecondary),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(
                  color: stepDone ? AppColors.successSubtle : AppColors.accentSubtle,
                  borderRadius: AppRadii.full,
                ),
                child: Text(
                  stepDone ? 'Completed' : 'In progress',
                  style: AppTypography.labelMd.copyWith(color: stepDone ? AppColors.success : AppColors.accent),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(step.title, style: AppTypography.headlineLgMobile),
          const SizedBox(height: AppSpacing.sm),
          Text(step.description, style: AppTypography.bodyMd.copyWith(color: AppColors.textSecondary, height: 1.45)),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              const Icon(Symbols.schedule, size: 16, color: AppColors.accent),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Estimated: ${formatDuration(step.estimated)} · Logged: ${formatDuration(step.logged)}',
                  style: AppTypography.bodyMd.copyWith(color: AppColors.textSecondary),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          Container(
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
                    Expanded(
                      child: Text('Progress', style: AppTypography.labelLg.copyWith(fontWeight: FontWeight.w600)),
                    ),
                    Text(
                      '$doneTasks of $totalTasks tasks ($pct%)',
                      style: AppTypography.bodyMd.copyWith(color: AppColors.textSecondary),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                ClipRRect(
                  borderRadius: AppRadii.full,
                  child: LinearProgressIndicator(
                    value: totalTasks == 0 ? (stepDone ? 1 : 0) : doneTasks / totalTasks,
                    minHeight: 6,
                    color: stepDone ? AppColors.success : AppColors.accent,
                    backgroundColor: AppColors.surfaceElevated,
                  ),
                ),
              ],
            ),
          ),
          if (step.adaptiveNote != null) ...[
            const SizedBox(height: AppSpacing.md),
            AdaptiveBanner(lead: 'Schedule balanced', reason: step.adaptiveNote!),
          ],
          const SizedBox(height: AppSpacing.xl),
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Flexible(child: Text('Work Breakdown', style: AppTypography.headlineMd)),
                    const SizedBox(width: AppSpacing.sm),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: const BoxDecoration(color: AppColors.surfaceElevated, borderRadius: AppRadii.full),
                      child: Text('$totalTasks', style: AppTypography.labelMd),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Material(
                color: AppColors.surfaceElevated,
                borderRadius: AppRadii.full,
                child: InkWell(
                  onTap: () => _openAddTaskSheet(context, ref, goal, step),
                  borderRadius: AppRadii.full,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 7),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Symbols.add, size: 16),
                        const SizedBox(width: 4),
                        Text('Add task', style: AppTypography.labelLg.copyWith(fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          if (step.tasks.isEmpty)
            Text('No tasks broken down yet.', style: AppTypography.bodyMd.copyWith(color: AppColors.textSecondary))
          else
            for (final (i, task) in step.tasks.indexed) ...[
              if (i > 0) const SizedBox(height: AppSpacing.sm),
              ChecklistItemCard(
                title: task.title,
                subtitle: task.subtitle,
                completed: task.completed,
                isHighlighted: task.isCurrent,
                badge: task.badge,
                onToggle: () => runGuarded(
                  context,
                  () => ref.read(goalsProvider.notifier).toggleTask(goal.id, step.id, task.id),
                ),
                onTap: () => context.push(AppRoutes.taskDetailPath(task.id)),
              ),
            ],
          if (step.scheduledSessions.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xl),
            Row(
              children: [
                Expanded(
                  child: Text('Scheduled Sessions (${step.scheduledSessions.length})', style: AppTypography.headlineMd),
                ),
                TextButton(
                  onPressed: () => context.go(AppRoutes.plan),
                  style: TextButton.styleFrom(foregroundColor: AppColors.accent),
                  child: const Text('See plan →'),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            for (final (i, s) in step.scheduledSessions.indexed) ...[
              if (i > 0) const SizedBox(height: AppSpacing.sm),
              Material(
                color: AppColors.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: AppRadii.lg,
                  side: const BorderSide(color: AppColors.dividerSubtle),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => context.push(AppRoutes.taskDetailPath(s.taskId)),
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: const BoxDecoration(color: AppColors.surfaceElevated, borderRadius: AppRadii.sm),
                          child: const Icon(Symbols.calendar_today, size: 18, color: AppColors.textSecondary),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(s.title, style: AppTypography.labelLg.copyWith(fontWeight: FontWeight.w600)),
                              Text(s.timeLabel, style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary)),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                          decoration: const BoxDecoration(
                            color: AppColors.surfaceElevated,
                            borderRadius: AppRadii.full,
                          ),
                          child: Text(s.statusLabel, style: AppTypography.labelMd),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ],
          ...[
            const SizedBox(height: AppSpacing.xl),
            Row(
              children: [
                Expanded(child: Text('Resources (${step.resources.length})', style: AppTypography.headlineMd)),
                TextButton.icon(
                  onPressed: () => showLinkSheet(
                    context,
                    onSave: (url, title, type) => ref.read(goalsProvider.notifier).addResource((
                      title: title,
                      url: url,
                      type: type,
                      goalId: null,
                      stepId: step.id,
                    )),
                  ),
                  icon: const Icon(Symbols.add_link, size: 18),
                  style: TextButton.styleFrom(foregroundColor: AppColors.accent),
                  label: const Text('Add link'),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            for (final (i, r) in step.resources.indexed) ...[
              if (i > 0) const SizedBox(height: AppSpacing.sm),
              ResourceItemTile(icon: r.icon, title: r.title, meta: r.meta, onTap: () => openLink(context, r.url)),
            ],
          ],
          if (step.dependsOnLabel != null || step.nextStepLabel != null) ...[
            const SizedBox(height: AppSpacing.xl),
            Container(
              padding: const EdgeInsets.all(AppSpacing.lg),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: AppRadii.lg,
                border: Border.all(color: AppColors.dividerSubtle),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('STEP CONTINUITY', style: AppTypography.labelSm.copyWith(color: AppColors.textSecondary)),
                  const SizedBox(height: AppSpacing.sm),
                  Row(
                    children: [
                      if (step.dependsOnLabel != null)
                        Expanded(
                          child: Row(
                            children: [
                              const Icon(Symbols.check_circle, size: 16, color: AppColors.success),
                              const SizedBox(width: 6),
                              Text('Depends on: ${step.dependsOnLabel}', style: AppTypography.bodyMd),
                            ],
                          ),
                        ),
                      if (step.nextStepLabel != null)
                        Text(
                          'Next: ${step.nextStepLabel} →',
                          style: AppTypography.labelLg.copyWith(fontWeight: FontWeight.w600),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.xl),
          FilledButton.icon(
            onPressed: () async {
              final messenger = ScaffoldMessenger.of(context);
              final ok = await runGuarded(
                context,
                () => ref.read(goalsProvider.notifier).toggleStepComplete(goal.id, step.id),
              );
              if (!ok) return;
              messenger
                ..hideCurrentSnackBar()
                ..showSnackBar(
                  SnackBar(content: Text(stepDone ? 'Step reopened.' : 'Step $numLabel marked complete.')),
                );
            },
            style: stepDone
                ? FilledButton.styleFrom(backgroundColor: AppColors.success, foregroundColor: AppColors.onAccent)
                : null,
            icon: const Icon(Symbols.done_all, size: 20),
            label: Text(stepDone ? 'Step Completed' : 'Mark Step Complete'),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Completing this step automatically advances your roadmap to ${step.nextStepLabel ?? 'the next step'} and redistributes remaining sessions.',
            textAlign: TextAlign.center,
            style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }
}
