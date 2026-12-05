import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/routing/app_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utilities/date_time_utils.dart';
import '../../../../shared/widgets/async_states.dart';
import '../../../../shared/widgets/kairon_sheet.dart';
import '../../../../shared/widgets/open_link.dart';
import '../../../plan/data/plan_repository.dart';
import '../../../plan/domain/plan_models.dart';
import '../../../settings/data/integrations_repository.dart';
import '../../../settings/presentation/widgets/github_sheet.dart';
import '../../../tasks/data/task_repository.dart';
import '../../../tasks/domain/task_models.dart';
import '../../data/focus_repository.dart';
import '../../domain/focus_models.dart';
import '../controllers/focus_controller.dart';

/// S19 — Session Summary & Plan Update (DESIGN.md §14 S19).
/// Visual proof of the product loop: execute -> observe -> reschedule -> explain.
class SessionSummaryScreen extends ConsumerWidget {
  const SessionSummaryScreen({super.key, required this.sessionId, this.finishResult});

  final String sessionId;
  final FocusFinishResult? finishResult;

  void _openEditNoteSheet(BuildContext context, WidgetRef ref, FocusSessionRecord session, String? currentNote) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => SheetTextControllerScope(
        initialText: currentNote ?? '',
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
              Text('Edit session note', style: AppTypography.headlineSm),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: controller,
                autofocus: true,
                maxLines: 4,
                decoration: const InputDecoration(hintText: 'Capture where to pick up next time…'),
              ),
              const SizedBox(height: AppSpacing.lg),
              FilledButton(
                onPressed: () async {
                  final trimmed = controller.text.trim();
                  final ok = await runGuarded(sheetCtx, () async {
                    await ref.read(focusRepositoryProvider).updateNote(session.id, trimmed);
                    ref.invalidate(focusSessionProvider(session.id));
                    if (session.taskId != null) {
                      ref.invalidate(taskDetailProvider(session.taskId!));
                      ref.invalidate(tasksProvider);
                    }
                  });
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

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessionAsync = ref.watch(focusSessionProvider(sessionId));
    final session = sessionAsync.value?.session ?? finishResult?.session;
    if (session == null) {
      return Scaffold(
        appBar: AppBar(
          backgroundColor: AppColors.canvas,
          leading: IconButton(
            onPressed: () => context.go(AppRoutes.today),
            icon: const Icon(Symbols.close),
          ),
          title: Text('Session Complete', style: AppTypography.headlineSm),
        ),
        body: Padding(
          padding: const EdgeInsets.all(AppSpacing.gutter),
          child: switch (sessionAsync) {
            AsyncValue(hasValue: true) => Center(
              child: Text(
                'Session summary is unavailable.',
                style: AppTypography.bodyLg.copyWith(color: AppColors.textSecondary),
              ),
            ),
            AsyncError() => LoadError(
              what: 'this session',
              onRetry: () => ref.invalidate(focusSessionProvider(sessionId)),
            ),
            _ => const LoadingSkeleton(),
          },
        ),
      );
    }

    final taskAsync = session.taskId == null ? null : ref.watch(taskDetailProvider(session.taskId!));
    final task =
        taskAsync?.value ??
        const TaskDetail(
          id: '',
          eyebrow: 'SESSION COMPLETE',
          breadcrumb: 'Today',
          statusLabel: 'Finished',
          title: 'Focus session',
          sessionTimeLabel: '',
          plannedDuration: Duration(minutes: 45),
          sessionSubtitle: '',
          syncReason: '',
          scope: '',
          checklist: [],
          resources: [],
        );
    final rawActual = session.actualMinutes ?? finishResult?.actualMinutes ?? 0;
    final actualMinutes = rawActual > 0 ? rawActual : 1;
    final plannedMinutes = finishResult?.plannedMinutes ?? session.plannedMinutes;
    final completedItems = task.checklist.where((c) => c.completed).toList();
    final remainingItems = task.checklist.where((c) => !c.completed).toList();
    final currentNote = session.note ?? taskAsync?.value?.note;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.canvas,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          onPressed: () => context.go('${AppRoutes.today}?changed=1'),
          tooltip: 'Close',
          icon: const Icon(Symbols.close, size: 22),
        ),
        title: Text('Session Complete', style: AppTypography.headlineSm),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.md),
            child: Semantics(
              button: true,
              label: 'Profile',
              child: InkResponse(
                onTap: () => context.go(AppRoutes.settings),
                child: const CircleAvatar(
                  radius: 18,
                  backgroundColor: AppColors.accent,
                  child: Icon(Symbols.person, size: 20, color: AppColors.onAccent),
                ),
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, AppSpacing.md, AppSpacing.gutter, AppSpacing.xxl),
        children: [
          Center(
            child: Container(
              width: 52,
              height: 52,
              decoration: const BoxDecoration(color: AppColors.successSubtle, shape: BoxShape.circle),
              child: const Icon(Symbols.check, size: 28, color: AppColors.success),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'SESSION FINISHED',
            textAlign: TextAlign.center,
            style: AppTypography.labelSm.copyWith(color: AppColors.textSecondary, letterSpacing: 1.2),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text('Session complete', textAlign: TextAlign.center, style: AppTypography.headlineLgMobile),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'You worked for $actualMinutes ${actualMinutes == 1 ? 'minute' : 'minutes'}.',
            textAlign: TextAlign.center,
            style: AppTypography.bodyLg.copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: AppSpacing.lg),
          _ContextCard(task: task, completedCount: completedItems.length),
          const SizedBox(height: AppSpacing.md),
          _StatTrioCard(
            plannedMinutes: plannedMinutes,
            actualMinutes: actualMinutes,
            completedCount: completedItems.length,
            totalCount: task.checklist.length,
          ),
          const SizedBox(height: AppSpacing.md),
          _WorkRecapCard(actualMinutes: actualMinutes, completedItems: completedItems, remainingItems: remainingItems),
          const SizedBox(height: AppSpacing.md),
          _PlanUpdatedCard(changesAsync: ref.watch(scheduleChangesProvider)),
          const SizedBox(height: AppSpacing.md),
          _SessionNoteCard(note: currentNote, onEdit: () => _openEditNoteSheet(context, ref, session, currentNote)),
          _GitHubActivityChip(since: session.startedAt),
          const SizedBox(height: AppSpacing.xl),
          FilledButton(onPressed: () => context.go('${AppRoutes.today}?changed=1'), child: const Text('Back to Today')),
          const SizedBox(height: AppSpacing.sm),
          OutlinedButton(
            onPressed: () => context.go('${AppRoutes.plan}?horizon=upcoming'),
            style: OutlinedButton.styleFrom(backgroundColor: AppColors.surfaceElevated, side: BorderSide.none),
            child: const Text('View updated schedule'),
          ),
        ],
      ),
    );
  }
}

class _ContextCard extends StatelessWidget {
  const _ContextCard({required this.task, required this.completedCount});
  final TaskDetail task;
  final int completedCount;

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
              const Icon(Symbols.folder_open, size: 15, color: AppColors.textSecondary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  task.eyebrow,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.labelSm.copyWith(color: AppColors.textSecondary),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(task.title, style: AppTypography.headlineSm),
          const SizedBox(height: AppSpacing.sm),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: const BoxDecoration(color: AppColors.surfaceElevated, borderRadius: AppRadii.full),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: const BoxDecoration(color: AppColors.accent, shape: BoxShape.circle),
                ),
                const SizedBox(width: 6),
                Text(
                  'In progress · $completedCount of ${task.checklist.length} items finished',
                  style: AppTypography.labelMd.copyWith(color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatTrioCard extends StatelessWidget {
  const _StatTrioCard({
    required this.plannedMinutes,
    required this.actualMinutes,
    required this.completedCount,
    required this.totalCount,
  });

  final int plannedMinutes;
  final int actualMinutes;
  final int completedCount;
  final int totalCount;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadii.lg,
        border: Border.all(color: AppColors.dividerSubtle),
      ),
      child: Row(
        children: [
          Expanded(
            child: _StatCell(label: 'PLANNED', value: '$plannedMinutes min'),
          ),
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
              decoration: const BoxDecoration(color: AppColors.surfaceElevated, borderRadius: AppRadii.md),
              child: _StatCell(label: 'ACTUAL', value: '$actualMinutes min'),
            ),
          ),
          Expanded(
            child: _StatCell(label: 'CHECKLIST', value: '$completedCount / $totalCount'),
          ),
        ],
      ),
    );
  }
}

class _StatCell extends StatelessWidget {
  const _StatCell({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(label, style: AppTypography.labelSm.copyWith(color: AppColors.textSecondary)),
        const SizedBox(height: 2),
        Text(value, style: AppTypography.headlineMd),
      ],
    );
  }
}

class _WorkRecapCard extends StatelessWidget {
  const _WorkRecapCard({required this.actualMinutes, required this.completedItems, required this.remainingItems});

  final int actualMinutes;
  final List<TaskChecklistItem> completedItems;
  final List<TaskChecklistItem> remainingItems;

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
              const Icon(Symbols.check_circle, size: 18, color: AppColors.success),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  'Completed in this session',
                  style: AppTypography.labelLg.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
              Text('${actualMinutes}m logged', style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary)),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          if (completedItems.isEmpty)
            Text(
              'Focus time logged toward your active step.',
              style: AppTypography.bodyMd.copyWith(color: AppColors.textSecondary),
            )
          else
            for (final (i, item) in completedItems.indexed) ...[
              if (i > 0) const SizedBox(height: AppSpacing.sm),
              Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: const BoxDecoration(color: AppColors.canvas, borderRadius: AppRadii.md),
                child: Row(
                  children: [
                    Container(
                      width: 22,
                      height: 22,
                      decoration: const BoxDecoration(color: AppColors.successSubtle, shape: BoxShape.circle),
                      child: const Icon(Symbols.check, size: 14, color: AppColors.success),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.title,
                            style: AppTypography.bodyMd.copyWith(
                              color: AppColors.textTertiary,
                              decoration: TextDecoration.lineThrough,
                              decorationColor: AppColors.textTertiary,
                            ),
                          ),
                          Text(item.subtitle, style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          if (remainingItems.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.lg),
            Row(
              children: [
                const Icon(Symbols.radio_button_unchecked, size: 18, color: AppColors.textSecondary),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text('Remaining work', style: AppTypography.labelLg.copyWith(fontWeight: FontWeight.w600)),
                ),
                Text('1h 00m estimated', style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary)),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            for (final (i, item) in remainingItems.indexed) ...[
              if (i > 0) const SizedBox(height: AppSpacing.sm),
              Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: const BoxDecoration(color: AppColors.surfaceElevated, borderRadius: AppRadii.md),
                child: Row(
                  children: [
                    Container(
                      width: 18,
                      height: 18,
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: AppRadii.xs,
                        border: Border.all(color: AppColors.dividerMuted),
                      ),
                      child: Center(
                        child: Container(
                          width: 6,
                          height: 6,
                          decoration: const BoxDecoration(color: AppColors.accent, shape: BoxShape.circle),
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(item.title, style: AppTypography.labelLg.copyWith(fontWeight: FontWeight.w600)),
                          Text(item.subtitle, style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _PlanUpdatedCard extends StatelessWidget {
  const _PlanUpdatedCard({required this.changesAsync});

  final AsyncValue<List<ScheduleChangeItem>> changesAsync;

  @override
  Widget build(BuildContext context) {
    final isLoading = changesAsync.isLoading && changesAsync.value == null;
    final allChanges = changesAsync.value ?? const <ScheduleChangeItem>[];
    final relevant = allChanges.where((c) => c.action != 'created').take(3).toList();
    final rows = relevant.isNotEmpty ? relevant : allChanges.take(3).toList();
    final summaryText = isLoading
        ? 'Checking recent schedule adjustments…'
        : rows.isNotEmpty
            ? rows.first.reason
            : 'Your remaining work stays balanced across open study slots while protecting fixed events and locked blocks.';

    Widget slotRow(ScheduleChangeItem item) {
      final start = item.afterStart ?? item.beforeStart;
      final end = item.afterEnd ?? item.beforeEnd;
      final timeLabel = start != null && end != null
          ? '${DateFormat('EEE').format(start)} · ${formatTimeRange(start, end)}'
          : item.action.toUpperCase();
      final durationLabel = item.duration != null ? formatDuration(item.duration!) : 'Updated';
      return Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: const BoxDecoration(color: AppColors.surface, borderRadius: AppRadii.md),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: const BoxDecoration(color: AppColors.surfaceElevated, borderRadius: AppRadii.sm),
              child: const Icon(Symbols.calendar_today, size: 18, color: AppColors.textSecondary),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(timeLabel, style: AppTypography.labelLg.copyWith(fontWeight: FontWeight.w600)),
                      ),
                      Text(durationLabel, style: AppTypography.labelMd.copyWith(color: AppColors.accent)),
                    ],
                  ),
                  Text(
                    item.taskTitle ?? item.reason,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated.withValues(alpha: 0.7),
        borderRadius: AppRadii.lg,
        border: Border.all(color: AppColors.dividerSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: const BoxDecoration(color: AppColors.accentWash, borderRadius: AppRadii.full),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Symbols.alt_route, size: 14, color: AppColors.accent),
                    const SizedBox(width: 4),
                    Text('ADAPTIVE UPDATE', style: AppTypography.labelSm.copyWith(color: AppColors.accent)),
                  ],
                ),
              ),
              Text(
                rows.isNotEmpty ? '${rows.length} recent ${rows.length == 1 ? 'change' : 'changes'}' : 'Schedule synced',
                style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text('Plan updated', style: AppTypography.headlineMd),
          const SizedBox(height: AppSpacing.xs),
          Text(
            summaryText,
            style: AppTypography.bodyMd.copyWith(color: AppColors.textSecondary, height: 1.45),
          ),
          if (rows.isNotEmpty) ...[
            for (final item in rows) ...[
              const SizedBox(height: AppSpacing.sm),
              slotRow(item),
            ],
          ],
          const SizedBox(height: AppSpacing.md),
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: const BoxDecoration(color: AppColors.surfaceElevated, borderRadius: AppRadii.md),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Symbols.info, size: 18, color: AppColors.textSecondary),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    rows.isNotEmpty
                        ? rows.first.reason
                        : 'Fixed commitments and locked sessions remain untouched.',
                    style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary, height: 1.4),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SessionNoteCard extends StatelessWidget {
  const _SessionNoteCard({required this.note, required this.onEdit});
  final String? note;
  final VoidCallback onEdit;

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
              const Icon(Symbols.edit_note, size: 18, color: AppColors.textSecondary),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text('Session Note', style: AppTypography.labelLg.copyWith(fontWeight: FontWeight.w600)),
              ),
              TextButton(
                onPressed: onEdit,
                style: TextButton.styleFrom(foregroundColor: AppColors.accent),
                child: const Text('Edit'),
              ),
            ],
          ),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: const BoxDecoration(color: AppColors.canvas, borderRadius: AppRadii.md),
            child: Text(note ?? 'No session note recorded.', style: AppTypography.bodyMd.copyWith(height: 1.45)),
          ),
        ],
      ),
    );
  }
}

/// Commits pushed since the session started: evidence of activity, not proof (planning.md §31).
class _GitHubActivityChip extends ConsumerWidget {
  const _GitHubActivityChip({required this.since});
  final DateTime since;

  static String _ago(DateTime t) {
    final d = DateTime.now().difference(t);
    if (d.inMinutes < 1) return 'just now';
    if (d.inHours < 1) return '${d.inMinutes} min ago';
    if (d.inDays < 1) return '${d.inHours} h ago';
    return '${d.inDays} d ago';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activity = ref.watch(githubActivityProvider(since));
    if (!activity.hasValue) return const SizedBox.shrink(); // loading or unreachable: the summary stands alone
    final a = activity.value;
    final latest = a?.recent.firstOrNull;
    final (title, subtitle, VoidCallback onTap) = switch (a) {
      null => ('GitHub activity', 'Connect GitHub to see commits from your sessions', () => showGitHubSheet(context)),
      _ when latest == null => (
        'GitHub activity',
        'No commits since this session started',
        () => showGitHubSheet(context),
      ),
      _ => (
        'GitHub activity · ${a.commitCount} ${a.commitCount == 1 ? 'commit' : 'commits'} pushed',
        'to ${latest.repo} · ${_ago(latest.occurredAt)}',
        () => openLink(context, latest.url == null ? null : Uri.tryParse(latest.url!)),
      ),
    };
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.md),
      child: _chip(title, subtitle, onTap),
    );
  }

  Widget _chip(String title, String subtitle, VoidCallback onTap) {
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
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: const BoxDecoration(color: AppColors.surfaceElevated, shape: BoxShape.circle),
                child: const Icon(Symbols.code, size: 18, color: AppColors.textSecondary),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: AppTypography.labelLg),
                    Text(subtitle, style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary)),
                  ],
                ),
              ),
              const Icon(Symbols.open_in_new, size: 18, color: AppColors.textSecondary),
            ],
          ),
        ),
      ),
    );
  }
}
