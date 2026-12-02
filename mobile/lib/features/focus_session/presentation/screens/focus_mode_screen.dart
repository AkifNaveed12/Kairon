import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/routing/app_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../shared/widgets/checklist_item_card.dart';
import '../../../../shared/widgets/not_yet_available.dart';
import '../../../../shared/widgets/resource_item_tile.dart';
import '../../../tasks/data/task_repository.dart';
import '../../../tasks/domain/task_models.dart';
import '../../domain/focus_timer.dart';
import '../controllers/focus_controller.dart';

/// S18 — Dark, calm Focus Mode (DESIGN.md §3.4 & §14 S18).
class FocusModeScreen extends ConsumerStatefulWidget {
  const FocusModeScreen({super.key, required this.sessionId});

  final String sessionId;

  @override
  ConsumerState<FocusModeScreen> createState() => _FocusModeScreenState();
}

class _FocusModeScreenState extends ConsumerState<FocusModeScreen> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      // Force immediate repaint from wall-clock timestamps when returning from background.
      setState(() {});
    }
  }

  void _openNoteSheet(TaskDetail task) {
    final controller = TextEditingController(text: task.note ?? '');
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.darkSurface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (sheetCtx) => Theme(
        data: AppTheme.focusDark,
        child: Padding(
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
                  decoration: BoxDecoration(
                    color: AppColors.onDarkSecondary.withValues(alpha: 0.4),
                    borderRadius: AppRadii.full,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text('Session note', style: AppTypography.headlineSm.copyWith(color: AppColors.onDarkPrimary)),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: controller,
                autofocus: true,
                maxLines: 4,
                style: AppTypography.bodyMd.copyWith(color: AppColors.onDarkPrimary),
                decoration: const InputDecoration(hintText: 'What did you discover or want to remember?'),
              ),
              const SizedBox(height: AppSpacing.lg),
              FilledButton(
                onPressed: () {
                  ref.read(tasksProvider.notifier).saveNote(task.id, controller.text);
                  Navigator.pop(sheetCtx);
                },
                child: const Text('Save note'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _finishSession(FocusSessionTimer timer, TaskDetail task) async {
    final elapsed = timer.elapsed(DateTime.now());
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dlgCtx) => Theme(
        data: AppTheme.focusDark,
        child: AlertDialog(
          backgroundColor: AppColors.darkSurface,
          shape: const RoundedRectangleBorder(borderRadius: AppRadii.xl),
          title: Text('Finish session?', style: AppTypography.headlineSm.copyWith(color: AppColors.onDarkPrimary)),
          content: Text(
            'You worked for ${FocusSessionTimer.formatElapsed(elapsed)} on ${task.title}.',
            style: AppTypography.bodyMd.copyWith(color: AppColors.onDarkSecondary),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dlgCtx, false),
              style: TextButton.styleFrom(foregroundColor: AppColors.onDarkSecondary),
              child: const Text('Keep going'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dlgCtx, true),
              child: const Text('Finish'),
            ),
          ],
        ),
      ),
    );
    if (confirmed == true && mounted) {
      context.go(AppRoutes.sessionSummaryPath(task.id), extra: elapsed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tasks = ref.watch(tasksProvider);
    final task = tasks[widget.sessionId] ?? tasks.values.first;
    final timer = ref.watch(focusTimerProvider(task.plannedDuration));
    final now = DateTime.now();
    final remaining = timer.remaining(now);
    final elapsed = timer.elapsed(now);
    final pctRemaining = (timer.remainingFraction(now) * 100).round();

    return Theme(
      data: AppTheme.focusDark,
      child: Scaffold(
        backgroundColor: AppColors.darkCanvas,
        appBar: AppBar(
          backgroundColor: AppColors.darkCanvas,
          surfaceTintColor: Colors.transparent,
          leadingWidth: 92,
          leading: TextButton.icon(
            onPressed: () => context.pop(),
            icon: const Icon(Symbols.close, size: 20, color: AppColors.onDarkPrimary),
            label: Text('Exit', style: AppTypography.labelLg.copyWith(color: AppColors.onDarkPrimary)),
          ),
          centerTitle: true,
          title: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: timer.isRunning ? AppColors.accent : AppColors.onDarkSecondary,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                'FOCUS MODE',
                style: AppTypography.labelSm.copyWith(color: AppColors.onDarkPrimary, letterSpacing: 1.4),
              ),
            ],
          ),
          actions: [
            IconButton(
              // shortcut: Focus mode preferences (keep-awake / chimes) are Wave 2.
              onPressed: () => showNotYetAvailable(context, 'Focus options'),
              tooltip: 'Focus options',
              icon: const Icon(Symbols.more_horiz, color: AppColors.onDarkPrimary),
            ),
            const Padding(
              padding: EdgeInsets.only(right: AppSpacing.md),
              child: CircleAvatar(
                radius: 18,
                backgroundColor: AppColors.accent,
                child: Icon(Symbols.person, size: 20, color: AppColors.onAccent),
              ),
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, AppSpacing.sm, AppSpacing.gutter, AppSpacing.xxl),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    task.eyebrow,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.labelSm.copyWith(color: AppColors.onDarkSecondary),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: const BoxDecoration(color: AppColors.darkSurfaceAlt, borderRadius: AppRadii.full),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: timer.isRunning ? AppColors.accent : AppColors.onDarkSecondary,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        timer.isRunning ? 'Active Focus' : 'Paused',
                        style: AppTypography.labelMd.copyWith(
                          color: timer.isRunning ? AppColors.accent : AppColors.onDarkSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              task.title,
              style: AppTypography.headlineLgMobile.copyWith(color: AppColors.onDarkPrimary),
            ),
            const SizedBox(height: AppSpacing.lg),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl, vertical: AppSpacing.xl),
              decoration: BoxDecoration(
                color: AppColors.darkSurface,
                borderRadius: AppRadii.lg,
                border: Border.all(color: AppColors.darkSurfaceAlt),
              ),
              child: Column(
                children: [
                  Text(
                    FocusSessionTimer.formatCountdown(remaining),
                    style: AppTypography.display.copyWith(color: AppColors.onDarkPrimary),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'remaining of ${task.plannedDuration.inMinutes} min planned session',
                    style: AppTypography.bodyMd.copyWith(color: AppColors.onDarkSecondary),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  ClipRRect(
                    borderRadius: AppRadii.full,
                    child: LinearProgressIndicator(
                      value: timer.elapsedFraction(now),
                      minHeight: 6,
                      color: AppColors.accent,
                      backgroundColor: AppColors.darkSurfaceAlt,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Row(
                    children: [
                      Text(
                        '${FocusSessionTimer.formatElapsed(elapsed)} elapsed',
                        style: AppTypography.bodySm.copyWith(color: AppColors.onDarkSecondary),
                      ),
                      const Spacer(),
                      Text(
                        '$pctRemaining% remaining',
                        style: AppTypography.bodySm.copyWith(color: AppColors.onDarkSecondary),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () => ref.read(focusTimerProvider(task.plannedDuration).notifier).togglePause(),
                    icon: Icon(timer.isRunning ? Symbols.pause : Symbols.play_arrow, size: 20, fill: 1),
                    label: Text(timer.isRunning ? 'Pause session' : 'Resume session'),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _finishSession(timer, task),
                    icon: const Icon(Symbols.flag, size: 20),
                    label: const Text('Finish session'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Center(
              child: TextButton.icon(
                onPressed: () => _openNoteSheet(task),
                icon: const Icon(Symbols.edit_note, size: 18, color: AppColors.onDarkSecondary),
                style: TextButton.styleFrom(foregroundColor: AppColors.onDarkSecondary),
                label: Text(task.note == null ? '+ Add session note' : 'Edit session note'),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Task Checklist',
                      style: AppTypography.headlineSm.copyWith(color: AppColors.onDarkPrimary),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                      decoration: const BoxDecoration(color: AppColors.darkSurfaceAlt, borderRadius: AppRadii.full),
                      child: Text(
                        '${task.completedChecklistCount} of ${task.checklist.length} completed',
                        style: AppTypography.labelSm.copyWith(color: AppColors.onDarkSecondary),
                      ),
                    ),
                  ],
                ),
                Text('Auto-saves', style: AppTypography.bodySm.copyWith(color: AppColors.onDarkSecondary)),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            for (final (i, item) in task.checklist.indexed) ...[
              if (i > 0) const SizedBox(height: AppSpacing.sm),
              ChecklistItemCard(
                title: item.title,
                subtitle: item.completed ? 'Resolved' : (item.isNext ? '• Current attention focus' : null),
                subtitleAccent: item.isNext,
                completed: item.completed,
                isHighlighted: item.isNext,
                onToggle: () => ref.read(tasksProvider.notifier).toggleChecklistItem(task.id, item.id),
              ),
            ],
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Tap to update progress directly in session.',
              textAlign: TextAlign.center,
              style: AppTypography.bodySm.copyWith(color: AppColors.onDarkSecondary),
            ),
            if (task.resources.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.xl),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Session Resources',
                      style: AppTypography.headlineSm.copyWith(color: AppColors.onDarkPrimary),
                    ),
                  ),
                  Text(
                    '${task.resources.length} referenced',
                    style: AppTypography.bodySm.copyWith(color: AppColors.onDarkSecondary),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              for (final (i, r) in task.resources.indexed) ...[
                if (i > 0) const SizedBox(height: AppSpacing.sm),
                ResourceItemTile(
                  icon: r.icon,
                  title: r.title,
                  meta: r.meta,
                  // shortcut: External resource URL launch needs url_launcher.
                  onTap: () => showNotYetAvailable(context, r.title),
                ),
              ],
            ],
            const SizedBox(height: AppSpacing.xl),
            Container(
              padding: const EdgeInsets.all(AppSpacing.lg),
              decoration: BoxDecoration(
                color: AppColors.darkSurface,
                borderRadius: AppRadii.lg,
                border: Border.all(color: AppColors.darkSurfaceAlt),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 2),
                    child: Icon(Symbols.sync_alt, size: 18, color: AppColors.accent),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: 'Plan in sync. ',
                            style: TextStyle(fontWeight: FontWeight.w600, color: AppColors.onDarkPrimary),
                          ),
                          TextSpan(
                            text:
                                'Finishing or pausing will automatically record your ${task.plannedDuration.inMinutes}m block and adapt tomorrow’s checks without breaking flow.',
                            style: const TextStyle(color: AppColors.onDarkSecondary),
                          ),
                        ],
                      ),
                      style: AppTypography.bodySm.copyWith(height: 1.45),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
