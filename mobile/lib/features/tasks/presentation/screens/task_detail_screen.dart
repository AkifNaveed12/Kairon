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
import '../../../../shared/widgets/open_link.dart';
import '../../../../shared/widgets/adaptive_banner.dart';
import '../../../../shared/widgets/async_states.dart';
import '../../../../shared/widgets/checklist_item_card.dart';
import '../../../../shared/widgets/kairon_sheet.dart';
import '../../../../shared/widgets/resource_item_tile.dart';
import '../../../focus_session/data/focus_repository.dart';
import '../../../plan/data/plan_repository.dart';
import '../../../plan/domain/plan_models.dart';
import '../../../plan/presentation/widgets/reschedule_sheet.dart';
import '../../data/task_repository.dart';
import '../../domain/task_models.dart';
import '../widgets/task_unavailable.dart';

/// S17 — Task detail & execution prep (DESIGN.md §14 S17).
class TaskDetailScreen extends ConsumerWidget {
  const TaskDetailScreen({super.key, required this.taskId});

  final String taskId;

  void _openAddChecklistSheet(BuildContext context, WidgetRef ref, TaskDetail task) {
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
              Text('Add checklist item', style: AppTypography.headlineSm),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: controller,
                autofocus: true,
                textInputAction: TextInputAction.done,
                decoration: const InputDecoration(hintText: 'What small sub-step do you need?'),
              ),
              const SizedBox(height: AppSpacing.lg),
              FilledButton(
                onPressed: () async {
                  if (controller.text.trim().isEmpty) return;
                  final ok = await runGuarded(
                    sheetCtx,
                    () => ref.read(tasksProvider.notifier).addChecklistItem(task.id, controller.text),
                  );
                  if (ok && sheetCtx.mounted) Navigator.pop(sheetCtx);
                },
                child: const Text('Add item'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openNoteSheet(BuildContext context, WidgetRef ref, TaskDetail task) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => SheetTextControllerScope(
        initialText: task.note ?? '',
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
              Text('Scratchpad note', style: AppTypography.headlineSm),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: controller,
                autofocus: true,
                maxLines: 4,
                decoration: const InputDecoration(hintText: 'Capture context, edge cases, or thoughts…'),
              ),
              const SizedBox(height: AppSpacing.lg),
              FilledButton(
                onPressed: () async {
                  final ok = await runGuarded(
                    sheetCtx,
                    () => ref.read(tasksProvider.notifier).saveNote(task.id, controller.text),
                  );
                  if (ok && sheetCtx.mounted) Navigator.pop(sheetCtx);
                },
                child: const Text('Save note'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _startFocus(BuildContext context, WidgetRef ref, TaskDetail task) async {
    final router = GoRouter.of(context);
    String? sessionId;
    final ok = await runGuarded(context, () async {
      final session = await ref
          .read(focusRepositoryProvider)
          .startSession(taskId: task.id, plannedMinutes: task.plannedDuration.inMinutes, note: task.note);
      sessionId = session.id;
    });
    if (ok && sessionId != null) {
      ref.invalidate(taskDetailProvider(task.id));
      ref.invalidate(tasksProvider);
      await router.push(AppRoutes.focusPath(sessionId!));
    }
  }

  Future<void> _openReschedule(BuildContext context, WidgetRef ref, TaskDetail task) async {
    final todayPlan = ref.read(todayPlanProvider).value;
    ScheduleBlock? matchingBlock;
    if (todayPlan != null) {
      for (final b in [...todayPlan.today.blocks, ...todayPlan.tomorrow.blocks]) {
        if (b.kind == BlockKind.session &&
            b.taskId == task.id &&
            b.status != BlockStatus.completed &&
            b.status != BlockStatus.missed &&
            b.id != null) {
          matchingBlock = b;
          break;
        }
      }
    }
    if (!context.mounted) return;
    if (matchingBlock != null) {
      await showBlockRescheduleSheet(context, ref, matchingBlock, planningVersion: todayPlan?.planningVersion);
    } else {
      await showHorizonRescheduleSheet(
        context,
        ref,
        taskId: task.id,
        planningVersion: todayPlan?.planningVersion,
        title: 'Reschedule window',
        intro: 'Find open time for "${task.title}" while protecting locked blocks and fixed events.',
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final taskAsync = ref.watch(taskDetailProvider(taskId));
    final task = taskAsync.value;
    if (task == null) return TaskUnavailable(taskId: taskId, task: taskAsync);

    return Scaffold(
      appBar: WorkspaceDetailAppBar(
        breadcrumb: task.breadcrumb,
        menuItems: [
          PopupMenuItem(
            onTap: () => _startFocus(context, ref, task),
            child: const Text('Start focus mode'),
          ),
          PopupMenuItem(
            onTap: () => _openReschedule(context, ref, task),
            child: const Text('Reschedule window'),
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
                  task.eyebrow,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.labelSm.copyWith(color: AppColors.textSecondary),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: const BoxDecoration(color: AppColors.surfaceElevated, borderRadius: AppRadii.full),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Symbols.schedule, size: 14, color: AppColors.textSecondary),
                    const SizedBox(width: 4),
                    Text(task.statusLabel, style: AppTypography.labelMd),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(task.title, style: AppTypography.headlineLgMobile),
          const SizedBox(height: AppSpacing.lg),
          _SessionMetaCard(
            timeLabel: task.sessionTimeLabel,
            durationMinutes: task.plannedDuration.inMinutes,
            subtitle: task.sessionSubtitle,
            onStart: () => _startFocus(context, ref, task),
          ),
          const SizedBox(height: AppSpacing.md),
          AdaptiveBanner(
            lead: 'Plan in sync',
            reason: task.syncReason,
            actionLabel: 'Reschedule window',
            actionBelow: true,
            onAction: () => _openReschedule(context, ref, task),
          ),
          const SizedBox(height: AppSpacing.xl),
          Text('SCOPE & ACCEPTANCE', style: AppTypography.labelSm.copyWith(color: AppColors.textSecondary)),
          const SizedBox(height: AppSpacing.sm),
          Container(
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: AppRadii.lg,
              border: Border.all(color: AppColors.dividerSubtle),
            ),
            child: Text(task.scope, style: AppTypography.bodyMd.copyWith(height: 1.5)),
          ),
          const SizedBox(height: AppSpacing.xl),
          Row(
            children: [
              Expanded(child: Text('Checklist (${task.checklist.length})', style: AppTypography.headlineMd)),
              TextButton.icon(
                onPressed: () => _openAddChecklistSheet(context, ref, task),
                icon: const Icon(Symbols.add, size: 18),
                style: TextButton.styleFrom(foregroundColor: AppColors.accent),
                label: const Text('Add item'),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          for (final (i, item) in task.checklist.indexed) ...[
            if (i > 0) const SizedBox(height: AppSpacing.sm),
            ChecklistItemCard(
              title: item.title,
              subtitle: item.subtitle,
              completed: item.completed,
              isHighlighted: item.isNext,
              badge: item.isNext ? 'Next up' : null,
              onToggle: () => runGuarded(
                context,
                () => ref.read(tasksProvider.notifier).toggleChecklistItem(task.id, item.id, completed: !item.completed),
              ),
            ),
          ],
          if (task.resources.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xl),
            Row(
              children: [
                Expanded(child: Text('Resources (${task.resources.length})', style: AppTypography.headlineMd)),
                Text('Execution aids', style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary)),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            for (final (i, r) in task.resources.indexed) ...[
              if (i > 0) const SizedBox(height: AppSpacing.sm),
              ResourceItemTile(
                icon: r.icon,
                title: r.title,
                meta: r.meta,
                onTap: () => openLink(context, r.url),
              ),
            ],
          ],
          const SizedBox(height: AppSpacing.xl),
          Row(
            children: [
              Expanded(child: Text('Notes', style: AppTypography.headlineMd)),
              TextButton.icon(
                onPressed: () => _openNoteSheet(context, ref, task),
                icon: const Icon(Symbols.add, size: 18),
                style: TextButton.styleFrom(foregroundColor: AppColors.accent),
                label: Text(task.note == null ? 'Add note' : 'Edit note'),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Material(
            color: AppColors.surface,
            shape: RoundedRectangleBorder(
              borderRadius: AppRadii.lg,
              side: const BorderSide(color: AppColors.dividerSubtle),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => _openNoteSheet(context, ref, task),
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Symbols.edit_note, size: 18, color: AppColors.textSecondary),
                        const SizedBox(width: AppSpacing.sm),
                        Text('Saved scratchpad', style: AppTypography.labelMd.copyWith(color: AppColors.textSecondary)),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      task.note ?? 'Tap to jot down notes before or during your session.',
                      style: AppTypography.bodyMd.copyWith(height: 1.45),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (task.dependsOn != null || task.nextTask != null) ...[
            const SizedBox(height: AppSpacing.xl),
            Container(
              padding: const EdgeInsets.all(AppSpacing.lg),
              decoration: const BoxDecoration(color: AppColors.surfaceElevated, borderRadius: AppRadii.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('FLOW & CONTEXT', style: AppTypography.labelSm.copyWith(color: AppColors.textSecondary)),
                  const SizedBox(height: AppSpacing.md),
                  if (task.dependsOn != null)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Symbols.check_circle, size: 18, color: AppColors.success),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text.rich(
                            TextSpan(
                              children: [
                                const TextSpan(text: 'Depends on: ', style: TextStyle(fontWeight: FontWeight.w600)),
                                TextSpan(text: task.dependsOn),
                              ],
                            ),
                            style: AppTypography.bodyMd,
                          ),
                        ),
                      ],
                    ),
                  if (task.dependsOn != null && task.nextTask != null) const SizedBox(height: AppSpacing.sm),
                  if (task.nextTask != null)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Symbols.arrow_forward, size: 18, color: AppColors.accent),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text.rich(
                            TextSpan(
                              children: [
                                const TextSpan(text: 'Next: ', style: TextStyle(fontWeight: FontWeight.w600)),
                                TextSpan(text: task.nextTask),
                              ],
                            ),
                            style: AppTypography.bodyMd,
                          ),
                        ),
                      ],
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

class _SessionMetaCard extends StatelessWidget {
  const _SessionMetaCard({
    required this.timeLabel,
    required this.durationMinutes,
    required this.subtitle,
    required this.onStart,
  });

  final String timeLabel;
  final int durationMinutes;
  final String subtitle;
  final VoidCallback onStart;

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
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Symbols.schedule, size: 20, color: AppColors.accent),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(text: timeLabel, style: AppTypography.headlineSm),
                      TextSpan(
                        text: ' ($durationMinutes min)',
                        style: AppTypography.bodyMd.copyWith(color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(subtitle, style: AppTypography.bodyMd.copyWith(color: AppColors.textSecondary)),
          const SizedBox(height: AppSpacing.lg),
          FilledButton.icon(
            onPressed: onStart,
            icon: const Icon(Symbols.play_arrow, size: 20, fill: 1),
            label: const Text('Start session'),
          ),
          const SizedBox(height: AppSpacing.sm),
          Material(
            color: AppColors.surfaceElevated,
            borderRadius: AppRadii.md,
            child: InkWell(
              onTap: onStart,
              borderRadius: AppRadii.md,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: 14),
                child: Row(
                  children: [
                    const Icon(Symbols.fullscreen, size: 20),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text('Start focus mode', style: AppTypography.labelLg.copyWith(fontWeight: FontWeight.w600)),
                    ),
                    Text(
                      'Timer & calm mode',
                      style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
