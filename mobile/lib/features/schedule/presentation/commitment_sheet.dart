import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/networking/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_elevation.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_radii.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utilities/date_time_utils.dart';
import '../../../shared/widgets/kairon_sheet.dart';
import '../data/calendar_repository.dart';

/// Wave 2 — manual fixed-commitment entry (S05 "Add manually"). Returns the saved commitment.
/// A routine suggestion the form opens pre-filled with (e.g. dinner every day 20:00–20:30).
typedef CommitmentPreset = ({String title, Set<int> days, TimeOfDay start, TimeOfDay end});

/// With [existing], edits that commitment (new time, days or name) instead of adding one.
Future<Commitment?> showCommitmentSheet(
  BuildContext context, {
  CommitmentPreset? preset,
  bool routine = false,
  Commitment? existing,
}) => showKaironSheet<Commitment>(
  context,
  title: existing != null
      ? (routine ? 'Edit routine' : 'Edit commitment')
      : (routine ? 'Add a daily routine' : 'Add a commitment'),
  intro: existing != null
      ? 'Kairon re-plans your sessions around the new time.'
      : routine
      ? 'Something you do at the same time most days. Kairon keeps that time free.'
      : 'Something with a fixed time. Kairon plans around it and never moves it.',
  builder: (_) => CommitmentForm(
    preset: preset,
    existing: existing,
    submitLabel: existing != null ? 'Save changes' : (routine ? 'Add routine' : 'Add commitment'),
  ),
);

class CommitmentForm extends ConsumerStatefulWidget {
  const CommitmentForm({super.key, this.preset, this.existing, this.submitLabel = 'Add commitment'});

  final CommitmentPreset? preset;
  final Commitment? existing;
  final String submitLabel;

  @override
  ConsumerState<CommitmentForm> createState() => _CommitmentFormState();
}

class _CommitmentFormState extends ConsumerState<CommitmentForm> {
  late final Commitment? _existing = widget.existing;
  late final _title = TextEditingController(text: _existing?.title ?? widget.preset?.title);
  late bool _weekly = _existing == null || _existing.weekdays != null;
  late final Set<int> _days = {...?_existing?.weekdays, ...?widget.preset?.days};
  late DateTime _date = _existing == null || _existing.startAt.isBefore(DateTime.now())
      ? DateUtils.dateOnly(DateTime.now()) // the date picker can't open on a past day
      : DateUtils.dateOnly(_existing.startAt);
  late TimeOfDay _start = _existing != null
      ? TimeOfDay.fromDateTime(_existing.startAt)
      : widget.preset?.start ?? const TimeOfDay(hour: 9, minute: 0);
  late TimeOfDay _end = _existing != null
      ? TimeOfDay.fromDateTime(_existing.endAt)
      : widget.preset?.end ?? const TimeOfDay(hour: 10, minute: 0);
  bool _busy = false;
  String? _error;

  static const _dayLetters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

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

  int get _minutes {
    final m = (_end.hour * 60 + _end.minute) - (_start.hour * 60 + _start.minute);
    return m <= 0 ? m + 24 * 60 : m;
  }

  bool get _overnight => _end.hour * 60 + _end.minute <= _start.hour * 60 + _start.minute;

  bool get _valid => _title.text.trim().isNotEmpty && (!_weekly || _days.isNotEmpty) && _start != _end;

  /// Weekly: the first selected weekday from today on; one time: the picked date.
  DateTime get _firstDay {
    if (!_weekly) return _date;
    final today = DateUtils.dateOnly(DateTime.now());
    return List.generate(7, (i) => today.add(Duration(days: i))).firstWhere((d) => _days.contains(d.weekday));
  }

  Future<void> _pickTime(bool start) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: start ? _start : _end,
      builder: (ctx, child) =>
          MediaQuery(data: MediaQuery.of(ctx).copyWith(alwaysUse24HourFormat: true), child: child!),
    );
    if (picked != null) setState(() => start ? _start = picked : _end = picked);
  }

  Future<void> _pickDate() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: today,
      lastDate: today.add(const Duration(days: 365)),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final day = _firstDay;
    final startAt = DateTime(day.year, day.month, day.day, _start.hour, _start.minute);
    final repo = ref.read(calendarRepositoryProvider);
    final title = _title.text.trim();
    final endAt = startAt.add(Duration(minutes: _minutes));
    final weekdays = _weekly ? (_days.toList()..sort()) : null;
    try {
      final existing = _existing;
      final saved = existing == null
          ? await repo.create(title: title, startAt: startAt, endAt: endAt, weekdays: weekdays)
          : await repo.update(existing.id, title: title, startAt: startAt, endAt: endAt, weekdays: weekdays);
      refreshAfterScheduleChange(ref);
      if (mounted) Navigator.pop(context, saved);
    } on ApiException catch (e) {
      setState(() {
        _busy = false;
        _error = e.code == 'SCHEDULE_CONFLICT'
            ? '${e.message} Fixed commitments can’t overlap — change the time or days.'
            : e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final duration = formatDuration(Duration(minutes: _minutes));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const FieldLabel('Name'),
        TextField(
          controller: _title,
          autofocus: widget.preset == null && _existing == null,
          maxLength: 200,
          textCapitalization: TextCapitalization.sentences,
          textInputAction: TextInputAction.done,
          decoration: const InputDecoration(hintText: 'e.g. Data Structures lecture', counterText: ''),
        ),
        const SizedBox(height: AppSpacing.lg),
        _RepeatToggle(weekly: _weekly, onChanged: (v) => setState(() => _weekly = v)),
        const SizedBox(height: AppSpacing.md),
        AnimatedSwitcher(
          duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : AppMotion.fast,
          child: _weekly
              ? Row(
                  key: const ValueKey('days'),
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    for (var d = 1; d <= 7; d++)
                      _DayToggle(
                        letter: _dayLetters[d - 1],
                        label: DateFormat.EEEE().format(DateTime(2024, 1, d)), // 2024-01-01 is a Monday
                        selected: _days.contains(d),
                        onTap: () => setState(() => _days.contains(d) ? _days.remove(d) : _days.add(d)),
                      ),
                  ],
                )
              : _Pill(
                  key: const ValueKey('date'),
                  icon: Symbols.calendar_today,
                  text: DateFormat.MMMEd().format(_date),
                  semantics: 'Date',
                  onTap: _pickDate,
                ),
        ),
        const SizedBox(height: AppSpacing.lg),
        const FieldLabel('Time'),
        Row(
          children: [
            Expanded(
              child: _Pill(
                icon: Symbols.schedule,
                text: _start.format24(),
                semantics: 'Starts',
                onTap: () => _pickTime(true),
              ),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: AppSpacing.sm),
              child: Icon(Symbols.arrow_forward, size: 18, color: AppColors.textSecondary),
            ),
            Expanded(
              child: _Pill(text: _end.format24(), semantics: 'Ends', onTap: () => _pickTime(false)),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          _start == _end
              ? 'Start and end can’t be the same.'
              : (_overnight ? '$duration · ends the next day' : duration),
          style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary),
        ),
        if (_error != null) ...[const SizedBox(height: AppSpacing.lg), FormErrorText(_error!)],
        const SizedBox(height: AppSpacing.xl),
        SheetSubmitButton(label: widget.submitLabel, busy: _busy, onPressed: _valid ? _save : null),
      ],
    );
  }
}

extension on TimeOfDay {
  String format24() => '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';
}

/// `Weekly | One time` segmented control (DESIGN.md §9.8).
class _RepeatToggle extends StatelessWidget {
  const _RepeatToggle({required this.weekly, required this.onChanged});
  final bool weekly;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget segment(String label, bool value) {
      final selected = weekly == value;
      return Expanded(
        child: Semantics(
          selected: selected,
          button: true,
          child: InkWell(
            onTap: () => onChanged(value),
            borderRadius: AppRadii.sm,
            child: AnimatedContainer(
              duration: AppMotion.fast,
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(
                color: selected ? AppColors.surface : Colors.transparent,
                borderRadius: AppRadii.sm,
                boxShadow: selected ? AppElevation.level2 : null,
              ),
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: AppTypography.labelLg.copyWith(
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  color: selected ? AppColors.textPrimary : AppColors.textSecondary,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: const BoxDecoration(color: AppColors.surfaceElevated, borderRadius: AppRadii.md),
      child: Row(children: [segment('Every week', true), segment('One time', false)]),
    );
  }
}

/// One weekday: 44 px circle, `surfaceElevated` → `accent` when chosen (S08 type-chip states).
class _DayToggle extends StatelessWidget {
  const _DayToggle({required this.letter, required this.label, required this.selected, required this.onTap});
  final String letter;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: label,
      selected: selected,
      button: true,
      excludeSemantics: true,
      child: Material(
        color: selected ? AppColors.accent : AppColors.surfaceElevated,
        shape: const CircleBorder(),
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: SizedBox.square(
            dimension: 44,
            child: Center(
              child: Text(
                letter,
                style: AppTypography.labelLg.copyWith(
                  fontWeight: FontWeight.w600,
                  color: selected ? AppColors.onAccent : AppColors.textPrimary,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Tappable value pill that opens a picker (DESIGN.md §9.7 attribute pills).
class _Pill extends StatelessWidget {
  const _Pill({super.key, required this.text, required this.semantics, required this.onTap, this.icon});
  final IconData? icon;
  final String text;
  final String semantics;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$semantics, $text',
      button: true,
      excludeSemantics: true,
      child: Material(
        color: AppColors.canvas,
        borderRadius: AppRadii.md,
        child: InkWell(
          onTap: onTap,
          borderRadius: AppRadii.md,
          child: Container(
            height: 48,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: Row(
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 20, color: AppColors.textSecondary),
                  const SizedBox(width: AppSpacing.sm),
                ],
                Text(text, style: AppTypography.bodyLg.copyWith(fontWeight: FontWeight.w600)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
