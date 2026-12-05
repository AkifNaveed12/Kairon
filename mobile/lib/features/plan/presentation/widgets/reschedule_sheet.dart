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
  final messenger = ScaffoldMessenger.of(context);
  final changed = await showKaironSheet<bool>(
    context,
    title: 'Reschedule session',
    intro: '${block.title} · ${formatTimeRange(block.start, block.end)}',
    builder: (sheetCtx) => _BlockRescheduleForm(
      block: block,
      onRunAction: (op, message) async {
        final ok = await runGuarded(sheetCtx, op);
        _invalidatePlanState(ref);
        if (!ok) return;
        if (sheetCtx.mounted) Navigator.pop(sheetCtx, true);
        messenger.showSnackBar(SnackBar(content: Text(message)));
      },
      onInvalidInput: (msg) {
        if (sheetCtx.mounted) ScaffoldMessenger.of(sheetCtx).showSnackBar(SnackBar(content: Text(msg)));
      },
      ref: ref,
      planningVersion: planningVersion,
    ),
  );
  return changed ?? false;
}

class _BlockRescheduleForm extends StatefulWidget {
  const _BlockRescheduleForm({
    required this.block,
    required this.ref,
    required this.planningVersion,
    required this.onRunAction,
    required this.onInvalidInput,
  });

  final ScheduleBlock block;
  final WidgetRef ref;
  final int? planningVersion;
  final Future<void> Function(Future<void> Function() op, String message) onRunAction;
  final ValueChanged<String> onInvalidInput;

  @override
  State<_BlockRescheduleForm> createState() => _BlockRescheduleFormState();
}

class _BlockRescheduleFormState extends State<_BlockRescheduleForm> {
  late DateTime _selectedDate = DateTime(widget.block.start.year, widget.block.start.month, widget.block.start.day);
  late TimeOfDay _selectedTime = TimeOfDay.fromDateTime(widget.block.start);
  late int _selectedMinutes = widget.block.duration.inMinutes.clamp(15, 180);
  late final TextEditingController _partialCtrl = TextEditingController(
    text: (widget.block.duration.inMinutes ~/ 2).clamp(5, 600).toString(),
  );
  bool _submitting = false;

  @override
  void dispose() {
    _partialCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit(Future<void> Function() op, String message) async {
    if (_submitting) return;
    setState(() => _submitting = true);
    try {
      await widget.onRunAction(op, message);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final proposedStart = DateTime(
      _selectedDate.year,
      _selectedDate.month,
      _selectedDate.day,
      _selectedTime.hour,
      _selectedTime.minute,
    );
    final proposedEnd = proposedStart.add(Duration(minutes: _selectedMinutes));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const FieldLabel('Move window'),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
                onPressed: _submitting
                    ? null
                    : () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: _selectedDate,
                          firstDate: DateTime.now().subtract(const Duration(days: 1)),
                          lastDate: DateTime.now().add(const Duration(days: 30)),
                        );
                        if (picked != null && mounted) setState(() => _selectedDate = picked);
                      },
                icon: const Icon(Symbols.calendar_today, size: 18),
                label: Text(DateFormat('EEE, MMM d').format(_selectedDate)),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
                onPressed: _submitting
                    ? null
                    : () async {
                        final picked = await showTimePicker(context: context, initialTime: _selectedTime);
                        if (picked != null && mounted) setState(() => _selectedTime = picked);
                      },
                icon: const Icon(Symbols.schedule, size: 18),
                label: Text(_selectedTime.format(context)),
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
                selected: _selectedMinutes == mins,
                onSelected: _submitting ? null : (_) => setState(() => _selectedMinutes = mins),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        FilledButton(
          onPressed: _submitting
              ? null
              : () => _submit(
                  () => widget.ref.read(planRepositoryProvider).moveBlock(
                    widget.block.id!,
                    start: proposedStart,
                    end: proposedEnd,
                    version: widget.block.version,
                    planningVersion: widget.planningVersion,
                  ),
                  'Moved session to ${DateFormat('MMM d').format(proposedStart)} ${_selectedTime.format(context)}.',
                ),
          child: Text(_submitting ? 'Updating…' : 'Save new window'),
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
                  controller: _partialCtrl,
                  enabled: !_submitting,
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
                onPressed: _submitting
                    ? null
                    : () {
                        final mins = int.tryParse(_partialCtrl.text.trim()) ?? 0;
                        if (mins <= 0 || mins > 600) {
                          widget.onInvalidInput('Enter minutes between 1 and 600.');
                          return;
                        }
                        _submit(
                          () => widget.ref.read(planRepositoryProvider).partialBlock(
                            widget.block.id!,
                            actualMinutes: mins,
                            version: widget.block.version,
                            planningVersion: widget.planningVersion,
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
                onPressed: _submitting
                    ? null
                    : () => _submit(
                        () => widget.ref.read(planRepositoryProvider).completeBlock(
                          widget.block.id!,
                          actualMinutes: widget.block.duration.inMinutes,
                          version: widget.block.version,
                          planningVersion: widget.planningVersion,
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
                onPressed: _submitting
                    ? null
                    : () => _submit(
                        () => widget.ref.read(planRepositoryProvider).missBlock(
                          widget.block.id!,
                          version: widget.block.version,
                          planningVersion: widget.planningVersion,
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
  }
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
  final messenger = ScaffoldMessenger.of(context);
  final changed = await showKaironSheet<bool>(
    context,
    title: title,
    intro: intro,
    builder: (sheetCtx) => _HorizonRescheduleForm(
      onSubmit: (selectedReason) async {
        final mon = weekStart != null ? startOfWeek(weekStart) : null;
        final end = mon?.add(const Duration(days: 7));
        final ok = await runGuarded(
          sheetCtx,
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
        if (sheetCtx.mounted) Navigator.pop(sheetCtx, true);
        messenger.showSnackBar(const SnackBar(content: Text('Schedule updated around your open time.')));
      },
    ),
  );
  return changed ?? false;
}

class _HorizonRescheduleForm extends StatefulWidget {
  const _HorizonRescheduleForm({required this.onSubmit});

  final Future<void> Function(String reason) onSubmit;

  @override
  State<_HorizonRescheduleForm> createState() => _HorizonRescheduleFormState();
}

class _HorizonRescheduleFormState extends State<_HorizonRescheduleForm> {
  String _selectedReason = 'manual';
  bool _submitting = false;

  @override
  Widget build(BuildContext context) {
    return Column(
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
                selected: _selectedReason == entry.$1,
                onSelected: _submitting ? null : (_) => setState(() => _selectedReason = entry.$1),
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
          onPressed: _submitting
              ? null
              : () async {
                  setState(() => _submitting = true);
                  try {
                    await widget.onSubmit(_selectedReason);
                  } finally {
                    if (mounted) setState(() => _submitting = false);
                  }
                },
          icon: const Icon(Symbols.alt_route, size: 18),
          label: Text(_submitting ? 'Updating…' : 'Update schedule'),
        ),
      ],
    );
  }
}
