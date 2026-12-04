import 'package:flutter/material.dart';

import '../../../../core/networking/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utilities/date_time_utils.dart';
import '../../../../shared/widgets/kairon_sheet.dart';
import '../../data/goals_repository.dart';
import '../../domain/goal_models.dart';

/// Wave 2 — add or edit a roadmap step (S15 "Add step", S16 "Edit step"). Closes itself once [onSave] succeeds.
Future<void> showStepSheet(
  BuildContext context, {
  required Future<void> Function(StepInput step) onSave,
  RoadmapStep? initial,
}) => showKaironSheet<void>(
  context,
  title: initial == null ? 'Add a step' : 'Edit step',
  intro: initial == null ? 'One concrete piece of the path. Kairon schedules it into your free time.' : null,
  builder: (_) => _StepForm(onSave: onSave, initial: initial),
);

class _StepForm extends StatefulWidget {
  const _StepForm({required this.onSave, this.initial});
  final Future<void> Function(StepInput step) onSave;
  final RoadmapStep? initial;

  @override
  State<_StepForm> createState() => _StepFormState();
}

class _StepFormState extends State<_StepForm> {
  static const _maxNotes = 500;
  static const _estimates = [30, 45, 60, 90, 120, 180];

  late final _title = TextEditingController(text: widget.initial?.title);
  late final _notes = TextEditingController(text: widget.initial?.description);
  late int? _minutes = switch (widget.initial?.estimated.inMinutes) {
    null || 0 => null,
    final m => m,
  };
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _title.addListener(() => setState(() {}));
    _notes.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _title.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final notes = _notes.text.trim();
    try {
      await widget.onSave((
        title: _title.text.trim(),
        description: notes.isEmpty ? null : notes,
        estimatedMinutes: _minutes,
      ));
      if (mounted) Navigator.pop(context);
    } on ApiException catch (e) {
      setState(() {
        _busy = false;
        _error = e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final estimates = {..._estimates, ?_minutes}.toList()..sort();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const FieldLabel('Step'),
        TextField(
          controller: _title,
          autofocus: widget.initial == null,
          maxLength: 200,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(hintText: 'e.g. Build a REST API with FastAPI', counterText: ''),
        ),
        const SizedBox(height: AppSpacing.lg),
        const FieldLabel('Notes (optional)'),
        TextField(
          controller: _notes,
          maxLength: _maxNotes,
          minLines: 2,
          maxLines: 4,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(hintText: 'What “done” looks like, links to follow…', counterText: ''),
        ),
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.xs),
          child: Text(
            '${_notes.text.length} / $_maxNotes',
            textAlign: TextAlign.end,
            style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        const FieldLabel('Estimated effort'),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            for (final m in estimates)
              _EstimateChip(
                label: formatDuration(Duration(minutes: m)),
                selected: _minutes == m,
                onTap: () => setState(() => _minutes = _minutes == m ? null : m),
              ),
          ],
        ),
        if (_error != null) ...[const SizedBox(height: AppSpacing.lg), FormErrorText(_error!)],
        const SizedBox(height: AppSpacing.xl),
        SheetSubmitButton(
          label: widget.initial == null ? 'Add step' : 'Save step',
          busy: _busy,
          onPressed: _title.text.trim().isEmpty ? null : _save,
        ),
      ],
    );
  }
}

/// Single-select estimate (S08 type-chip states); tapping the chosen one clears it.
class _EstimateChip extends StatelessWidget {
  const _EstimateChip({required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: selected,
    button: true,
    child: Material(
      color: selected ? AppColors.accent : AppColors.surfaceElevated,
      borderRadius: AppRadii.full,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadii.full,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44, minWidth: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            child: Center(
              widthFactor: 1,
              child: Text(
                label,
                style: AppTypography.labelLg.copyWith(color: selected ? AppColors.onAccent : AppColors.textPrimary),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
