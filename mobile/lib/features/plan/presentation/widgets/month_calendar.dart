import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utilities/date_time_utils.dart';
import '../../data/plan_repository.dart';
import '../../domain/plan_models.dart';

/// Month view of the plan: Kairon sessions, classes and Google Calendar events on one grid (DESIGN.md §9.8).
/// Built from the same week plans the Week view uses, so both always agree.
class MonthCalendar extends ConsumerStatefulWidget {
  const MonthCalendar({super.key, required this.dayBuilder});

  /// Renders the selected day's blocks (the Plan screen's own day section).
  final Widget Function(DayPlan day) dayBuilder;

  @override
  ConsumerState<MonthCalendar> createState() => _MonthCalendarState();
}

class _MonthCalendarState extends ConsumerState<MonthCalendar> {
  late DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  late DateTime _selected = DateUtils.dateOnly(DateTime.now());

  List<DateTime> get _weekStarts {
    final first = startOfWeek(_month);
    final nextMonth = DateTime(_month.year, _month.month + 1);
    return [for (var w = first; w.isBefore(nextMonth); w = DateTime(w.year, w.month, w.day + 7)) w];
  }

  void _shiftMonth(int delta) => setState(() {
    _month = DateTime(_month.year, _month.month + delta);
    final now = DateTime.now();
    _selected = now.year == _month.year && now.month == _month.month ? DateUtils.dateOnly(now) : _month;
  });

  @override
  Widget build(BuildContext context) {
    final weeks = [for (final w in _weekStarts) ref.watch(weekPlanProvider(w))];
    final failed = weeks.any((w) => w.hasError);
    final days = <DateTime, DayPlan>{
      for (final w in weeks)
        for (final d in w.value?.days ?? const <DayPlan>[]) DateUtils.dateOnly(d.date): d,
    };
    final selectedDay = days[_selected];
    final today = DateUtils.dateOnly(DateTime.now());

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconButton(
              onPressed: () => _shiftMonth(-1),
              tooltip: 'Previous month',
              icon: const Icon(Symbols.chevron_left, size: 22),
            ),
            Expanded(
              child: Text(
                DateFormat('MMMM y').format(_month),
                textAlign: TextAlign.center,
                style: AppTypography.headlineSm.copyWith(fontSize: 19),
              ),
            ),
            IconButton(
              onPressed: () => _shiftMonth(1),
              tooltip: 'Next month',
              icon: const Icon(Symbols.chevron_right, size: 22),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: [
            for (final label in const ['M', 'T', 'W', 'T', 'F', 'S', 'S'])
              Expanded(
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: AppTypography.labelSm.copyWith(color: AppColors.textSecondary),
                ),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        for (final weekStart in _weekStarts)
          Row(
            children: [
              for (final date in [
                for (var i = 0; i < 7; i++) DateTime(weekStart.year, weekStart.month, weekStart.day + i),
              ])
                Expanded(
                  child: _DayCell(
                    date: date,
                    inMonth: date.month == _month.month,
                    isToday: date == today,
                    selected: date == _selected,
                    day: days[date],
                    onTap: () => setState(() => _selected = date),
                  ),
                ),
            ],
          ),
        const SizedBox(height: AppSpacing.sm),
        const _Legend(),
        const SizedBox(height: AppSpacing.xl),
        if (failed)
          _Message(
            text: 'Couldn’t load part of this month. Your data is safe.',
            action: 'Try again',
            onAction: () {
              for (final w in _weekStarts) {
                ref.invalidate(weekPlanProvider(w));
              }
            },
          )
        else if (selectedDay == null)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: AppSpacing.xl),
            child: Center(child: CircularProgressIndicator(color: AppColors.accent)),
          )
        else if (selectedDay.blocks.isEmpty)
          _Message(text: 'Nothing planned on ${DateFormat('EEEE, MMM d').format(_selected)}.')
        else
          widget.dayBuilder(selectedDay),
      ],
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.date,
    required this.inMonth,
    required this.isToday,
    required this.selected,
    required this.day,
    required this.onTap,
  });

  final DateTime date;
  final bool inMonth;
  final bool isToday;
  final bool selected;
  final DayPlan? day;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final sessions = day?.sessions.length ?? 0;
    final fixed = day?.blocks.where((b) => b.kind == BlockKind.fixed).length ?? 0;
    final textColor = selected
        ? AppColors.onAccent
        : inMonth
        ? AppColors.textPrimary
        : AppColors.textTertiary;
    final label = DateFormat('EEEE, MMMM d').format(date);
    return Semantics(
      button: true,
      selected: selected,
      label: '$label, $sessions session${sessions == 1 ? '' : 's'}, $fixed event${fixed == 1 ? '' : 's'}',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.all(2),
        child: Material(
          color: selected ? AppColors.accent : Colors.transparent,
          borderRadius: AppRadii.sm,
          child: InkWell(
            borderRadius: AppRadii.sm,
            onTap: onTap,
            child: Container(
              height: 48,
              decoration: isToday && !selected
                  ? BoxDecoration(
                      borderRadius: AppRadii.sm,
                      border: Border.all(color: AppColors.accent),
                    )
                  : null,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    '${date.day}',
                    style: AppTypography.labelLg.copyWith(
                      color: textColor,
                      fontWeight: isToday || selected ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (sessions > 0) _Dot(color: selected ? AppColors.onAccent : AppColors.accent),
                      if (sessions > 0 && fixed > 0) const SizedBox(width: 3),
                      if (fixed > 0) _Dot(color: selected ? AppColors.onAccent : AppColors.textSecondary),
                      if (sessions == 0 && fixed == 0) const SizedBox(height: 5),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.color});
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: 5,
    height: 5,
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
  );
}

class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) {
    final style = AppTypography.bodySm.copyWith(color: AppColors.textSecondary);
    return Wrap(
      spacing: AppSpacing.lg,
      runSpacing: AppSpacing.xs,
      alignment: WrapAlignment.center,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const _Dot(color: AppColors.accent),
            const SizedBox(width: 6),
            Text('Kairon sessions', style: style),
          ],
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const _Dot(color: AppColors.textSecondary),
            const SizedBox(width: 6),
            Text('Classes & calendar events', style: style),
          ],
        ),
      ],
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.text, this.action, this.onAction});
  final String text;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(AppSpacing.lg),
    decoration: const BoxDecoration(color: AppColors.surfaceElevated, borderRadius: AppRadii.lg),
    child: Column(
      children: [
        Text(
          text,
          textAlign: TextAlign.center,
          style: AppTypography.bodyMd.copyWith(color: AppColors.textSecondary),
        ),
        if (action != null) ...[
          const SizedBox(height: AppSpacing.sm),
          TextButton(onPressed: onAction, child: Text(action!)),
        ],
      ],
    ),
  );
}
