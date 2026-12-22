import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../shared/widgets/async_states.dart';
import '../../../../shared/widgets/kairon_sheet.dart';
import '../../../plan/data/plan_repository.dart';
import '../../../profile/data/profile_repository.dart';

TimeOfDay _parseTod(String hhmm) {
  final parts = hhmm.split(':');
  return TimeOfDay(
    hour: (int.tryParse(parts.firstOrNull ?? '') ?? 22).clamp(0, 23),
    minute: (int.tryParse(parts.elementAtOrNull(1) ?? '') ?? 0).clamp(0, 59),
  );
}

String _formatTod(TimeOfDay tod) =>
    '${tod.hour.toString().padLeft(2, '0')}:${tod.minute.toString().padLeft(2, '0')}';

/// Wave 2 Planning preferences editor (DESIGN.md §15, planning.md §25).
Future<bool> showPlanningPreferencesSheet(
  BuildContext context,
  WidgetRef ref, {
  required PlanningPreferences initial,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final saved = await showKaironSheet<bool>(
    context,
    title: 'Planning preferences',
    intro: 'Guides pacing, session lengths, breaks, and sleep protection without breaking fixed commitments.',
    builder: (sheetCtx) => _PlanningPreferencesForm(
      initial: initial,
      onSaved: (next) async {
        final ok = await runGuarded(
          sheetCtx,
          () => ref.read(profileRepositoryProvider).update(preferences: next),
        );
        if (!ok) return;
        ref
          ..invalidate(profileProvider)
          ..invalidate(todayPlanProvider)
          ..invalidate(weekPlanProvider)
          ..invalidate(scheduleChangesProvider);
        if (sheetCtx.mounted) Navigator.pop(sheetCtx, true);
        messenger.showSnackBar(const SnackBar(content: Text('Planning preferences updated.')));
      },
    ),
  );
  return saved ?? false;
}

class _PlanningPreferencesForm extends StatefulWidget {
  const _PlanningPreferencesForm({required this.initial, required this.onSaved});

  final PlanningPreferences initial;
  final Future<void> Function(PlanningPreferences next) onSaved;

  @override
  State<_PlanningPreferencesForm> createState() => _PlanningPreferencesFormState();
}

class _PlanningPreferencesFormState extends State<_PlanningPreferencesForm> {
  late PlanningPreferences _draft = widget.initial;
  late final TextEditingController _minCtrl = TextEditingController(text: widget.initial.minimumDayMinutes.toString());
  late final TextEditingController _normalCtrl = TextEditingController(
    text: widget.initial.normalDayMinutes.toString(),
  );
  late final TextEditingController _deepCtrl = TextEditingController(
    text: widget.initial.deepWorkDayMinutes.toString(),
  );
  String? _validationError;
  bool _submitting = false;

  @override
  void dispose() {
    _minCtrl.dispose();
    _normalCtrl.dispose();
    _deepCtrl.dispose();
    super.dispose();
  }

  PlanningPreferences _buildCandidate() => _draft.copyWith(
    minimumDayMinutes: int.tryParse(_minCtrl.text.trim()) ?? -1,
    normalDayMinutes: int.tryParse(_normalCtrl.text.trim()) ?? -1,
    deepWorkDayMinutes: int.tryParse(_deepCtrl.text.trim()) ?? -1,
  );

  Future<void> _pickTime(String current, ValueChanged<String> onSelected) async {
    final picked = await showTimePicker(context: context, initialTime: _parseTod(current));
    if (picked != null) {
      setState(() {
        onSelected(_formatTod(picked));
        _validationError = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const FieldLabel('Daily pacing mode'),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xs,
          children: [
            for (final mode in DayMode.values)
              ChoiceChip(
                label: Text(mode.label),
                selected: _draft.dayMode == mode,
                onSelected: (_) => setState(() {
                  _draft = _draft.copyWith(dayMode: mode);
                  _validationError = null;
                }),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        const FieldLabel('Daily target (minutes)'),
        Row(
          children: [
            Expanded(
              child: TextField(
                key: const Key('pref-min-day'),
                controller: _minCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Minimum', isDense: true),
                onChanged: (_) => setState(() => _validationError = null),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: TextField(
                key: const Key('pref-normal-day'),
                controller: _normalCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Normal', isDense: true),
                onChanged: (_) => setState(() => _validationError = null),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: TextField(
                key: const Key('pref-deep-day'),
                controller: _deepCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Deep work', isDense: true),
                onChanged: (_) => setState(() => _validationError = null),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        const FieldLabel('Preferred session length'),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xs,
          children: [
            for (final mins in const [25, 45, 60, 90, 120])
              ChoiceChip(
                label: Text('${mins}m'),
                selected: _draft.preferredSessionMinutes == mins,
                onSelected: (_) => setState(() {
                  _draft = _draft.copyWith(preferredSessionMinutes: mins);
                  _validationError = null;
                }),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        const FieldLabel('Break between sessions'),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xs,
          children: [
            for (final mins in const [0, 5, 10, 15, 20, 30])
              ChoiceChip(
                label: Text(mins == 0 ? 'None' : '${mins}m'),
                selected: _draft.breakMinutes == mins,
                onSelected: (_) => setState(() {
                  _draft = _draft.copyWith(breakMinutes: mins);
                  _validationError = null;
                }),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        const FieldLabel('Cutoff & sleep window'),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 48),
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              ),
              onPressed: _submitting
                  ? null
                  : () => _pickTime(
                      _draft.latestWorkTime,
                      (v) => _draft = _draft.copyWith(latestWorkTime: v),
                    ),
              icon: const Icon(Symbols.schedule, size: 18),
              label: Text('Stop work ${_draft.latestWorkTime}'),
            ),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 48),
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              ),
              onPressed: _submitting
                  ? null
                  : () => _pickTime(
                      _draft.sleepStart,
                      (v) => _draft = _draft.copyWith(sleepStart: v),
                    ),
              icon: const Icon(Symbols.bedtime, size: 18),
              label: Text('Sleep ${_draft.sleepStart}'),
            ),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 48),
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              ),
              onPressed: _submitting
                  ? null
                  : () => _pickTime(
                      _draft.sleepEnd,
                      (v) => _draft = _draft.copyWith(sleepEnd: v),
                    ),
              icon: const Icon(Symbols.wb_sunny, size: 18),
              label: Text('Wake ${_draft.sleepEnd}'),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        const FieldLabel('Bedtime extension'),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xs,
          children: [
            for (final mins in const [0, 30, 60])
              ChoiceChip(
                label: Text(mins == 0 ? 'Never' : 'Up to ${mins}m'),
                selected: _draft.maxSleepDelayMinutes == mins,
                onSelected: (_) => setState(() => _draft = _draft.copyWith(maxSleepDelayMinutes: mins)),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Only when a weekly goal would otherwise fall short, after the rest of the week is full.',
          style: AppTypography.bodySm.copyWith(color: AppColors.textTertiary),
        ),
        if (_validationError != null) ...[
          const SizedBox(height: AppSpacing.md),
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: const BoxDecoration(color: AppColors.errorSubtle, borderRadius: AppRadii.md),
            child: Row(
              children: [
                const Icon(Symbols.error_outline, size: 18, color: AppColors.error),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    _validationError!,
                    style: AppTypography.bodySm.copyWith(color: AppColors.error),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
        FilledButton(
          onPressed: _submitting
              ? null
              : () async {
                  final candidate = _buildCandidate();
                  final err = candidate.validate();
                  if (err != null) {
                    setState(() => _validationError = err);
                    return;
                  }
                  setState(() => _submitting = true);
                  try {
                    await widget.onSaved(candidate);
                  } finally {
                    if (mounted) setState(() => _submitting = false);
                  }
                },
          child: Text(_submitting ? 'Saving…' : 'Save preferences'),
        ),
      ],
    );
  }
}
