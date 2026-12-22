import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/networking/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../shared/widgets/kairon_sheet.dart';
import '../../../goals/data/goals_repository.dart';
import '../../../goals/domain/goal_models.dart';
import '../../../plan/data/plan_repository.dart';
import '../../data/task_repository.dart';

/// Quick add (DESIGN.md §15): one task → the server re-plans around it (task create triggers rescheduling).
Future<void> showQuickAddSheet(BuildContext context, {String? goalId}) => showKaironSheet<void>(
  context,
  title: 'Add a task',
  intro: 'Kairon finds time for it in your plan.',
  builder: (_) => _QuickAddForm(initialGoalId: goalId),
);

const _durations = [25, 45, 60, 90, 120];

class _QuickAddForm extends ConsumerStatefulWidget {
  const _QuickAddForm({this.initialGoalId});
  final String? initialGoalId;

  @override
  ConsumerState<_QuickAddForm> createState() => _QuickAddFormState();
}

class _QuickAddFormState extends ConsumerState<_QuickAddForm> {
  final _title = TextEditingController();
  int _minutes = 45;
  String _priority = 'normal';
  late String? _goalId = widget.initialGoalId;
  DateTime? _deadline;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _title.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _pickDeadline() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _deadline ?? now.add(const Duration(days: 7)),
      firstDate: now,
      lastDate: now.add(const Duration(days: 730)),
    );
    // End of the chosen day, so "due Friday" means all of Friday.
    if (picked != null) setState(() => _deadline = DateTime(picked.year, picked.month, picked.day, 23, 59));
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(taskRepositoryProvider)
          .createTask(
            title: _title.text.trim(),
            goalId: _goalId,
            estimateMinutes: _minutes,
            priority: _priority,
            deadline: _deadline,
          );
      ref
        ..invalidate(todayPlanProvider)
        ..invalidate(weekPlanProvider)
        ..invalidate(scheduleChangesProvider)
        ..invalidate(tasksProvider)
        ..invalidate(goalsProvider);
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.pop(context);
      messenger.showSnackBar(const SnackBar(content: Text('Task added. Your plan has been updated.')));
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final goals = (ref.watch(goalsProvider).value ?? const <GoalItem>[])
        .where((g) => g.status != GoalStatus.completed)
        .toList();
    final canSave = _title.text.trim().isNotEmpty && !_busy;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const FieldLabel('Task'),
        TextField(
          controller: _title,
          autofocus: true,
          maxLength: 120,
          textCapitalization: TextCapitalization.sentences,
          textInputAction: TextInputAction.done,
          decoration: const InputDecoration(hintText: 'e.g. Revise chapter 4', counterText: ''),
        ),
        const SizedBox(height: AppSpacing.lg),
        const FieldLabel('How long will it take?'),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            for (final m in _durations)
              SheetChoiceChip(
                label: m < 60 ? '${m}m' : '${m ~/ 60}h${m % 60 == 0 ? '' : ' ${m % 60}m'}',
                selected: _minutes == m,
                onTap: () => setState(() => _minutes = m),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        const FieldLabel('Priority'),
        Wrap(
          spacing: AppSpacing.sm,
          children: [
            for (final (value, label) in const [('low', 'Low'), ('normal', 'Normal'), ('high', 'High')])
              SheetChoiceChip(
                label: label,
                selected: _priority == value,
                onTap: () => setState(() => _priority = value),
              ),
          ],
        ),
        if (goals.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.lg),
          const FieldLabel('Goal (optional)'),
          DropdownButtonFormField<String?>(
            initialValue: _goalId,
            isExpanded: true,
            decoration: const InputDecoration(),
            items: [
              const DropdownMenuItem(value: null, child: Text('No goal')),
              for (final g in goals)
                DropdownMenuItem(
                  value: g.id,
                  child: Text(g.title, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: (v) => setState(() => _goalId = v),
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
        const FieldLabel('Due date (optional)'),
        Material(
          color: AppColors.surface,
          shape: const RoundedRectangleBorder(
            borderRadius: AppRadii.md,
            side: BorderSide(color: AppColors.dividerMuted),
          ),
          child: InkWell(
            borderRadius: AppRadii.md,
            onTap: _pickDeadline,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                child: Row(
                  children: [
                    const Icon(Symbols.event, size: 20, color: AppColors.textSecondary),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        _deadline == null ? 'No due date' : DateFormat('EEE, MMM d').format(_deadline!),
                        style: AppTypography.bodyMd.copyWith(
                          color: _deadline == null ? AppColors.textSecondary : AppColors.textPrimary,
                        ),
                      ),
                    ),
                    if (_deadline != null)
                      IconButton(
                        tooltip: 'Clear due date',
                        onPressed: () => setState(() => _deadline = null),
                        icon: const Icon(Symbols.close, size: 18),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (_error != null) ...[const SizedBox(height: AppSpacing.lg), FormErrorText(_error!)],
        const SizedBox(height: AppSpacing.xl),
        SheetSubmitButton(label: 'Add task', busy: _busy, onPressed: canSave ? _save : null),
      ],
    );
  }
}
