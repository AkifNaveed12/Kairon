import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/networking/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../shared/widgets/async_states.dart';
import '../../../../shared/widgets/kairon_sheet.dart';
import '../../data/goals_repository.dart';
import '../../domain/goal_models.dart';

/// Edit a goal's title, outcome, priority and target date.
Future<void> showEditGoalSheet(BuildContext context, GoalItem goal) => showKaironSheet<void>(
  context,
  title: 'Edit goal',
  builder: (_) => _EditGoalForm(goal: goal),
);

class _EditGoalForm extends ConsumerStatefulWidget {
  const _EditGoalForm({required this.goal});
  final GoalItem goal;

  @override
  ConsumerState<_EditGoalForm> createState() => _EditGoalFormState();
}

class _EditGoalFormState extends ConsumerState<_EditGoalForm> {
  late final _title = TextEditingController(text: widget.goal.title);
  late final _description = TextEditingController(text: widget.goal.description);
  late String _priority = widget.goal.priority;
  late DateTime? _target = widget.goal.targetDate;
  late int? _weekly = widget.goal.weeklyTargetMinutes;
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
    _description.dispose();
    super.dispose();
  }

  Future<void> _pickTarget() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _target ?? now.add(const Duration(days: 30)),
      firstDate: DateTime(now.year - 1),
      lastDate: now.add(const Duration(days: 3650)),
    );
    if (picked != null) setState(() => _target = picked);
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(goalsProvider.notifier).updateGoal(widget.goal.id, (
        title: _title.text,
        description: _description.text,
        priority: _priority,
        targetDate: _target,
        weeklyTargetMinutes: _weekly,
      ));
      if (mounted) Navigator.pop(context);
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const FieldLabel('Goal'),
        TextField(
          controller: _title,
          maxLength: 120,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(counterText: ''),
        ),
        const SizedBox(height: AppSpacing.lg),
        const FieldLabel('Outcome (optional)'),
        TextField(
          controller: _description,
          minLines: 2,
          maxLines: 4,
          maxLength: 400,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(hintText: 'What does done look like?'),
        ),
        const SizedBox(height: AppSpacing.md),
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
        const SizedBox(height: AppSpacing.lg),
        const FieldLabel('Target date'),
        Material(
          color: AppColors.surface,
          shape: const RoundedRectangleBorder(
            borderRadius: AppRadii.md,
            side: BorderSide(color: AppColors.dividerMuted),
          ),
          child: InkWell(
            borderRadius: AppRadii.md,
            onTap: _pickTarget,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                child: Row(
                  children: [
                    const Icon(Symbols.flag, size: 20, color: AppColors.textSecondary),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        _target == null ? 'No target date' : DateFormat('EEE, MMM d, y').format(_target!),
                        style: AppTypography.bodyMd.copyWith(
                          color: _target == null ? AppColors.textSecondary : AppColors.textPrimary,
                        ),
                      ),
                    ),
                    if (_target != null)
                      IconButton(
                        tooltip: 'Clear target date',
                        onPressed: () => setState(() => _target = null),
                        icon: const Icon(Symbols.close, size: 18),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        const FieldLabel('Hours per week'),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            for (final m in weeklyTargetOptions)
              SheetChoiceChip(
                label: m == null ? 'None' : weeklyTargetLabel(m),
                selected: _weekly == m,
                onTap: () => setState(() => _weekly = m),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Kairon spreads these hours over the week and moves missed time into your free slots.',
          style: AppTypography.bodySm.copyWith(color: AppColors.textTertiary),
        ),
        if (_error != null) ...[const SizedBox(height: AppSpacing.lg), FormErrorText(_error!)],
        const SizedBox(height: AppSpacing.xl),
        SheetSubmitButton(label: 'Save changes', busy: _busy, onPressed: _title.text.trim().isEmpty ? null : _save),
      ],
    );
  }
}

/// Archived goals with a way back. Archiving hides a goal from planning without deleting its history.
Future<void> showGoalArchiveSheet(BuildContext context) => showKaironSheet<void>(
  context,
  title: 'Archived goals',
  intro: 'Archived goals are out of your plan. Restore one to plan it again.',
  builder: (_) => const _ArchiveList(),
);

final _archivedGoalsProvider = FutureProvider.autoDispose<List<GoalItem>>(
  (ref) => ref.watch(goalsRepositoryProvider).fetchArchivedGoals(),
);

class _ArchiveList extends ConsumerWidget {
  const _ArchiveList();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(_archivedGoalsProvider);
    return async.when(
      loading: () => const Padding(
        padding: EdgeInsets.symmetric(vertical: AppSpacing.xl),
        child: Center(child: CircularProgressIndicator(color: AppColors.accent)),
      ),
      error: (_, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Couldn’t load archived goals. Your data is safe.', style: AppTypography.bodyMd),
          const SizedBox(height: AppSpacing.md),
          OutlinedButton(onPressed: () => ref.invalidate(_archivedGoalsProvider), child: const Text('Try again')),
        ],
      ),
      data: (goals) => goals.isEmpty
          ? Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
              child: Text(
                'No archived goals.',
                textAlign: TextAlign.center,
                style: AppTypography.bodyMd.copyWith(color: AppColors.textSecondary),
              ),
            )
          : Column(
              children: [
                for (final g in goals)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Symbols.inventory_2, color: AppColors.textSecondary),
                    title: Text(g.title, style: AppTypography.bodyLg),
                    subtitle: Text(
                      g.priorityLabel,
                      style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary),
                    ),
                    trailing: TextButton(
                      onPressed: () async {
                        final ok = await runGuarded(
                          context,
                          () => ref.read(goalsProvider.notifier).setStatus(g.id, GoalLifecycle.active),
                        );
                        if (ok) ref.invalidate(_archivedGoalsProvider);
                      },
                      child: const Text('Restore'),
                    ),
                  ),
              ],
            ),
    );
  }
}
