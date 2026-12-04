import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utilities/date_time_utils.dart';
import '../../../../shared/widgets/async_states.dart';
import '../../../../shared/widgets/kairon_sheet.dart';
import '../../../goals/data/goals_repository.dart';
import '../../../tasks/data/task_repository.dart';
import '../../data/plan_repository.dart';
import '../../domain/plan_models.dart';

void _invalidatePlanState(WidgetRef ref) {
  ref
    ..invalidate(todayPlanProvider)
    ..invalidate(weekPlanProvider)
    ..invalidate(scheduleChangesProvider)
    ..invalidate(tasksProvider)
    ..invalidate(goalsProvider);
}

/// Wave 2 block action & reschedule bottom sheet (planning.md §24).
Future<bool> showBlockRescheduleSheet(
  BuildContext context,
  WidgetRef ref,
  ScheduleBlock block, {
  int? planningVersion,
}) async {
  if (block.id == null) return false;
  var changed = false;
  var selectedDate = DateTime(block.start.year, block.start.month, block.start.day);
  var selectedTime = TimeOfDay.fromDateTime(block.start);
  var selectedMinutes = block.duration.inMinutes.clamp(15, 180);
  final partialController = TextEditingController(
    text: (block.duration.inMinutes ~/ 2).clamp(5, 600).toString(),
  );

  try {
    await showKaironSheet<void>(
      context,
      title: 'Reschedule session',
      intro: '${block.title} · ${formatTimeRange(block.start, block.end)}',
      builder: (sheetCtx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final proposedStart = DateTime(
            selectedDate.year,
            selectedDate.month,
            selectedDate.day,
            selectedTime.hour,
            selectedTime.minute,
          );
          final proposedEnd = proposedStart.add(Duration(minutes: selectedMinutes));

          Future<void> runAction(Future<void> Function() op, String message) async {
            final ok = await runGuarded(ctx, op);
            _invalidatePlanState(ref);
            if (!ok) return;
            changed = true;
            if (ctx.mounted) {
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
            }
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const FieldLabel('Move window'),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
                      onPressed: () async {
                        final picked = await showDatePicker(
                          context: ctx,
                          initialDate: selectedDate,
                          firstDate: DateTime.now().subtract(const Duration(days: 1)),
                          lastDate: DateTime.now().add(const Duration(days: 30)),
                        );
                        if (picked != null) setModalState(() => selectedDate = picked);
                      },
                      icon: const Icon(Symbols.calendar_today, size: 18),
                      label: Text(DateFormat('EEE, MMM d').format(selectedDate)),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
                      onPressed: () async {
                        final picked = await showTimePicker(context: ctx, initialTime: selectedTime);
                        if (picked != null) setModalState(() => selectedTime = picked);
                      },
                      icon: const Icon(Symbols.schedule, size: 18),
                      label: Text(selectedTime.format(ctx)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              const FieldLabel('Duration'),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.xs,
                children: [
                  for (final mins in const [30, 45, 60, 90])
                    ChoiceChip(
                      label: Text('${mins}m'),
                      selected: selectedMinutes == mins,
                      onSelected: (_) => setModalState(() => selectedMinutes = mins),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              FilledButton(
                onPressed: () => runAction(
                  () => ref.read(planRepositoryProvider).moveBlock(
                    block.id!,
                    start: proposedStart,
                    end: proposedEnd,
                    version: block.version,
                    planningVersion: planningVersion,
                  ),
                  'Moved session to ${DateFormat('MMM d').format(proposedStart)} ${selectedTime.format(ctx)}.',
                ),
                child: const Text('Save new window'),
              ),
              const SizedBox(height: AppSpacing.xl),
              const Divider(color: AppColors.dividerSubtle),
              const SizedBox(height: AppSpacing.md),
              const FieldLabel('Log progress or adjust week'),
              Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.surfaceElevated.withValues(alpha: 0.6),
                  borderRadius: AppRadii.md,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: partialController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Minutes completed',
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 48),
                        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                      ),
                      onPressed: () {
                        final mins = int.tryParse(partialController.text.trim()) ?? 0;
                        if (mins <= 0 || mins > 600) {
                          ScaffoldMessenger.of(ctx).showSnackBar(
                            const SnackBar(content: Text('Enter minutes between 1 and 600.')),
                          );
                          return;
                        }
                        runAction(
                          () => ref.read(planRepositoryProvider).partialBlock(
                            block.id!,
                            actualMinutes: mins,
                            version: block.version,
                            planningVersion: planningVersion,
                          ),
                          'Logged ${mins}m and redistributed remaining work.',
                        );
                      },
                      child: const Text('Log partial'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
                      onPressed: () => runAction(
                        () => ref.read(planRepositoryProvider).completeBlock(
                          block.id!,
                          actualMinutes: block.duration.inMinutes,
                          version: block.version,
                          planningVersion: planningVersion,
                        ),
                        'Marked completed and synced remaining plan.',
                      ),
                      icon: const Icon(Symbols.check_circle, size: 18, color: AppColors.success),
                      label: const Text('Complete'),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
                      onPressed: () => runAction(
                        () => ref.read(planRepositoryProvider).missBlock(
                          block.id!,
                          version: block.version,
                          planningVersion: planningVersion,
                        ),
                        'Marked missed and replanned upcoming slots.',
                      ),
                      icon: const Icon(Symbols.event_busy, size: 18, color: AppColors.accent),
                      label: const Text('Mark missed'),
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  } finally {
    partialController.dispose();
  }
  return changed;
}

/// Wave 2 horizon rebalance sheet for S11 "Adjust plan", S16 "Reschedule all", and S17 task rescheduling.
Future<bool> showHorizonRescheduleSheet(
  BuildContext context,
  WidgetRef ref, {
  DateTime? weekStart,
  String? taskId,
  int? planningVersion,
  String title = 'Rebalance schedule',
  String intro = 'Re-plans unlocked future sessions while protecting completed history, fixed commitments, and locked blocks.',
}) async {
  var changed = false;
  var selectedReason = 'manual';

  await showKaironSheet<void>(
    context,
    title: title,
    intro: intro,
    builder: (ctx) => StatefulBuilder(
      builder: (modalCtx, setModalState) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const FieldLabel('Reason'),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: [
              for (final entry in const [
                ('manual', 'Rebalance week'),
                ('deadline_changed', 'Priority & deadlines'),
                ('availability_changed', 'Fit availability'),
              ])
                ChoiceChip(
                  label: Text(entry.$2),
                  selected: selectedReason == entry.$1,
                  onSelected: (_) => setModalState(() => selectedReason = entry.$1),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            'Kairon keeps fixed events and locked sessions where they are and explains every moved block.',
            style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: AppSpacing.lg),
          FilledButton.icon(
            onPressed: () async {
              final mon = weekStart != null ? startOfWeek(weekStart) : null;
              final end = mon?.add(const Duration(days: 7));
              final ok = await runGuarded(
                modalCtx,
                () => ref.read(planRepositoryProvider).reschedule(
                  start: mon,
                  end: end,
                  reason: selectedReason,
                  taskId: taskId,
                  planningVersion: planningVersion,
                ),
              );
              _invalidatePlanState(ref);
              if (!ok) return;
              changed = true;
              if (modalCtx.mounted) {
                Navigator.pop(modalCtx);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Schedule updated around your open time.')),
                );
              }
            },
            icon: const Icon(Symbols.alt_route, size: 18),
            label: const Text('Update schedule'),
          ),
        ],
      ),
    ),
  );
  return changed;
}
