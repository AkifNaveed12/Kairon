import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/networking/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../shared/widgets/kairon_sheet.dart';
import '../../data/weekly_targets_repository.dart';

/// Wave 2 — set or change this week's target for a goal (S15 pacing line).
/// [onSave] gets the metric and value; [onRemove] is offered when editing.
Future<void> showWeeklyTargetSheet(
  BuildContext context, {
  required Future<void> Function(TargetMetric metric, int value) onSave,
  WeeklyTarget? initial,
  Future<void> Function()? onRemove,
}) => showKaironSheet<void>(
  context,
  title: initial == null ? 'Set a weekly target' : 'Weekly target',
  intro: 'A realistic amount for this week. Kairon paces your plan around it.',
  builder: (_) => _TargetForm(onSave: onSave, initial: initial, onRemove: onRemove),
);

class _TargetForm extends StatefulWidget {
  const _TargetForm({required this.onSave, this.initial, this.onRemove});
  final Future<void> Function(TargetMetric metric, int value) onSave;
  final WeeklyTarget? initial;
  final Future<void> Function()? onRemove;

  @override
  State<_TargetForm> createState() => _TargetFormState();
}

class _TargetFormState extends State<_TargetForm> {
  late TargetMetric _metric = widget.initial?.metric ?? TargetMetric.items;
  late final _value = TextEditingController(text: widget.initial?.targetValue.toString());
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _value.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _value.dispose();
    super.dispose();
  }

  int? get _parsed => switch (int.tryParse(_value.text)) {
    final v? when v >= 1 && v <= 100000 => v,
    _ => null,
  };

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
      if (mounted) Navigator.pop(context);
    } on ApiException catch (e) {
      setState(() {
        _busy = false;
        _error = e.code == 'CONFLICT'
            ? 'This goal already has a ${_metric.label.toLowerCase()} target this week.'
            : e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.initial != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const FieldLabel('Count'),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            for (final m in editing ? [_metric] : TargetMetric.values) // a saved target keeps its metric
              SheetChoiceChip(label: m.label, selected: _metric == m, onTap: () => setState(() => _metric = m)),
          ],
        ),
        if (_metric != TargetMetric.items) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(
            '${_metric.label} are counted from focus sessions.',
            style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary),
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
        FieldLabel('Target this week (${_metric.unit})'),
        TextField(
          controller: _value,
          autofocus: true,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
          decoration: InputDecoration(hintText: _metric == TargetMetric.minutes ? 'e.g. 300' : 'e.g. 3'),
        ),
        if (_error != null) ...[const SizedBox(height: AppSpacing.lg), FormErrorText(_error!)],
        const SizedBox(height: AppSpacing.xl),
        SheetSubmitButton(
          label: editing ? 'Save target' : 'Set target',
          busy: _busy,
          onPressed: _parsed == null ? null : () => _run(() => widget.onSave(_metric, _parsed!)),
        ),
        if (widget.onRemove != null) ...[
          const SizedBox(height: AppSpacing.sm),
          TextButton(
            onPressed: _busy ? null : () => _run(widget.onRemove!),
            style: TextButton.styleFrom(foregroundColor: AppColors.textSecondary),
            child: const Text('Remove target'),
          ),
        ],
      ],
    );
  }
}
