import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../shared/widgets/kairon_sheet.dart';
import '../../../goals/data/goals_repository.dart';

/// Manual roadmap builder: ordered steps, each with an optional time estimate. Returns the steps, or null if closed.
Future<List<StepInput>?> showRoadmapBuilderSheet(BuildContext context, {String? goalTitle}) =>
    showKaironSheet<List<StepInput>>(
      context,
      title: 'Build your roadmap',
      intro: goalTitle == null
          ? 'Add the steps in the order you want to do them.'
          : 'Steps for “$goalTitle”, in the order you want to do them.',
      builder: (_) => const _BuilderForm(),
    );

class _StepRow {
  _StepRow() : title = TextEditingController(), hours = TextEditingController();
  final TextEditingController title;
  final TextEditingController hours;

  void dispose() {
    title.dispose();
    hours.dispose();
  }
}

class _BuilderForm extends StatefulWidget {
  const _BuilderForm();

  @override
  State<_BuilderForm> createState() => _BuilderFormState();
}

class _BuilderFormState extends State<_BuilderForm> {
  static const _maxSteps = 20;
  final List<_StepRow> _rows = [_StepRow(), _StepRow()];

  @override
  void dispose() {
    for (final r in _rows) {
      r.dispose();
    }
    super.dispose();
  }

  List<StepInput> get _steps => [
    for (final r in _rows)
      if (r.title.text.trim().isNotEmpty)
        (
          title: r.title.text.trim(),
          description: null,
          estimatedMinutes: switch (int.tryParse(r.hours.text)) {
            final h? when h > 0 => h * 60,
            _ => null,
          },
        ),
  ];

  void _move(int i, int delta) => setState(() {
    final row = _rows.removeAt(i);
    _rows.insert(i + delta, row);
  });

  @override
  Widget build(BuildContext context) {
    final steps = _steps;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < _rows.length; i++) ...[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 28,
                height: 48,
                alignment: Alignment.center,
                child: Text(
                  '${i + 1}',
                  style: AppTypography.labelLg.copyWith(color: AppColors.textSecondary, fontWeight: FontWeight.w600),
                ),
              ),
              Expanded(
                child: TextField(
                  controller: _rows[i].title,
                  onChanged: (_) => setState(() {}),
                  maxLength: 120,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    hintText: i == 0 ? 'e.g. Learn the basics' : 'Next step',
                    counterText: '',
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              SizedBox(
                width: 64,
                child: TextField(
                  controller: _rows[i].hours,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(3)],
                  decoration: const InputDecoration(hintText: 'hrs'),
                ),
              ),
              PopupMenuButton<VoidCallback>(
                tooltip: 'Step options',
                icon: const Icon(Symbols.more_vert, size: 20),
                onSelected: (action) => action(),
                itemBuilder: (_) => [
                  if (i > 0) PopupMenuItem(value: () => _move(i, -1), child: const Text('Move up')),
                  if (i < _rows.length - 1) PopupMenuItem(value: () => _move(i, 1), child: const Text('Move down')),
                  if (_rows.length > 1)
                    PopupMenuItem(
                      value: () => setState(() => _rows.removeAt(i).dispose()),
                      child: Text('Remove step', style: AppTypography.bodyMd.copyWith(color: AppColors.error)),
                    ),
                ],
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        if (_rows.length < _maxSteps)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => setState(() => _rows.add(_StepRow())),
              icon: const Icon(Symbols.add, size: 20),
              label: const Text('Add step'),
              style: TextButton.styleFrom(foregroundColor: AppColors.accent),
            ),
          ),
        const SizedBox(height: AppSpacing.sm),
        Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: const BoxDecoration(color: AppColors.surfaceElevated, borderRadius: AppRadii.md),
          child: Text(
            'Hours are optional. Kairon uses them to spread each step across your free time.',
            style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary),
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        FilledButton(
          onPressed: steps.isEmpty ? null : () => Navigator.pop(context, steps),
          child: Text(
            steps.isEmpty ? 'Add at least one step' : 'Use ${steps.length} step${steps.length == 1 ? '' : 's'}',
          ),
        ),
      ],
    );
  }
}

/// Compact description for the roadmap record, bounded to [maxLength].
String describeSteps(List<StepInput> steps, int maxLength) {
  final text = [for (var i = 0; i < steps.length; i++) '${i + 1}. ${steps[i].title}'].join('\n');
  return text.length > maxLength ? text.substring(0, maxLength) : text;
}
