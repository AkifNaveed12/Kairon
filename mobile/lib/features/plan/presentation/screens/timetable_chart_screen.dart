import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/routing/app_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utilities/date_time_utils.dart';
import '../../../../shared/widgets/async_states.dart';
import '../../../../shared/widgets/kairon_sheet.dart';
import '../../../../shared/widgets/segmented_tabs.dart';
import '../../../profile/data/profile_repository.dart';
import '../../data/plan_repository.dart';
import '../../domain/plan_models.dart';

enum TimetableRange {
  week('Week'),
  month('Month');

  const TimetableRange(this.label);
  final String label;
}

enum TimetableLayer {
  sessions('Sessions'),
  fixed('Fixed'),
  done('Done'),
  sleep('Sleep');

  const TimetableLayer(this.label);
  final String label;
}

/// One bar on a day's track, in minutes after that day's wake-up time.
@immutable
class TimelineBar {
  const TimelineBar({required this.block, required this.startMin, required this.endMin});
  final ScheduleBlock block;
  final int startMin;
  final int endMin;
}

int _minutesOf(String hhmm) {
  final p = hhmm.split(':');
  return int.parse(p[0]) * 60 + int.parse(p[1]);
}

/// Groups blocks by *waking* day: a session at 00:30 belongs to the evening before, as people think of it.
Map<DateTime, List<TimelineBar>> layoutBars(Iterable<ScheduleBlock> blocks, {required int wakeMinutes}) {
  final rows = <DateTime, List<TimelineBar>>{};
  for (final b in blocks) {
    final tod = b.start.hour * 60 + b.start.minute;
    final cal = DateTime(b.start.year, b.start.month, b.start.day);
    final day = tod < wakeMinutes ? cal.subtract(const Duration(days: 1)) : cal;
    final origin = day.add(Duration(minutes: wakeMinutes));
    final s = b.start.difference(origin).inMinutes.clamp(0, 1440);
    final e = b.end.difference(origin).inMinutes.clamp(0, 1440);
    if (e > s) rows.putIfAbsent(day, () => []).add(TimelineBar(block: b, startMin: s, endMin: e));
  }
  return rows;
}

bool _isDone(ScheduleBlock b) => b.status == BlockStatus.completed;

bool _visible(ScheduleBlock b, Set<TimetableLayer> layers) => switch (b.kind) {
  BlockKind.fixed => layers.contains(TimetableLayer.fixed),
  BlockKind.buffer => false,
  BlockKind.session => layers.contains(_isDone(b) ? TimetableLayer.done : TimetableLayer.sessions),
};

/// The whole timetable as a Gantt chart: one track per day, hours across, week or month at a glance.
class TimetableChartScreen extends ConsumerStatefulWidget {
  const TimetableChartScreen({super.key});

  @override
  ConsumerState<TimetableChartScreen> createState() => _TimetableChartScreenState();
}

class _TimetableChartScreenState extends ConsumerState<TimetableChartScreen> {
  TimetableRange _range = TimetableRange.week;
  DateTime _anchor = DateUtils.dateOnly(DateTime.now());
  final Set<TimetableLayer> _layers = {...TimetableLayer.values};

  List<DateTime> get _days {
    if (_range == TimetableRange.week) {
      final mon = startOfWeek(_anchor);
      return [for (var i = 0; i < 7; i++) mon.add(Duration(days: i))];
    }
    final first = DateTime(_anchor.year, _anchor.month);
    final count = DateUtils.getDaysInMonth(_anchor.year, _anchor.month);
    return [for (var i = 0; i < count; i++) DateTime(first.year, first.month, i + 1)];
  }

  void _shift(int dir) => setState(
    () => _anchor = _range == TimetableRange.week
        ? _anchor.add(Duration(days: 7 * dir))
        : DateTime(_anchor.year, _anchor.month + dir),
  );

  String get _periodLabel {
    final days = _days;
    if (_range == TimetableRange.month) return DateFormat.yMMMM().format(_anchor);
    return '${DateFormat.MMMd().format(days.first)} – ${DateFormat.MMMd().format(days.last)}';
  }

  bool get _isCurrent {
    final today = DateUtils.dateOnly(DateTime.now());
    return _days.any((d) => DateUtils.isSameDay(d, today));
  }

  @override
  Widget build(BuildContext context) {
    final prefs = ref.watch(profileProvider).value?.preferences ?? const PlanningPreferences();
    final days = _days;
    // The month view needs every week that touches it (week fetches are cached, so paging back is instant).
    final weekStarts = {for (final d in days) startOfWeek(d)}.toList()
      ..add(startOfWeek(days.first).subtract(const Duration(days: 7))); // late sessions of the night before
    final weeks = [for (final w in weekStarts) ref.watch(weekPlanProvider(w))];
    final failed = weeks.any((w) => w.hasError && !w.hasValue);
    final loading = weeks.any((w) => !w.hasValue && !w.hasError);
    final blocks = [
      for (final w in weeks)
        for (final d in w.value?.days ?? const <DayPlan>[]) ...d.blocks,
    ];

    final wake = _minutesOf(prefs.sleepEnd);
    final rows = layoutBars(blocks.where((b) => _visible(b, _layers)), wakeMinutes: wake);
    final inRange = [
      for (final d in days) ...?rows[d],
    ].map((b) => b.block).where((b) => b.kind == BlockKind.session).toList();
    final planned = inRange.fold(Duration.zero, (t, b) => t + b.end.difference(b.start));
    final done = inRange.where(_isDone).fold(Duration.zero, (t, b) => t + b.end.difference(b.start));

    return Scaffold(
      appBar: AppBar(title: const Text('Timetable')),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, AppSpacing.sm, AppSpacing.gutter, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SegmentedTabs<TimetableRange>(
                  values: TimetableRange.values,
                  selected: _range,
                  label: (r) => r.label,
                  onChanged: (r) => setState(() => _range = r),
                ),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    IconButton(
                      onPressed: () => _shift(-1),
                      tooltip: _range == TimetableRange.week ? 'Previous week' : 'Previous month',
                      icon: const Icon(Symbols.chevron_left, size: 22),
                    ),
                    Expanded(
                      child: Text(_periodLabel, textAlign: TextAlign.center, style: AppTypography.headlineSm),
                    ),
                    IconButton(
                      onPressed: () => _shift(1),
                      tooltip: _range == TimetableRange.week ? 'Next week' : 'Next month',
                      icon: const Icon(Symbols.chevron_right, size: 22),
                    ),
                  ],
                ),
                if (!_isCurrent)
                  Center(
                    child: TextButton(
                      onPressed: () => setState(() => _anchor = DateUtils.dateOnly(DateTime.now())),
                      style: TextButton.styleFrom(foregroundColor: AppColors.accent),
                      child: Text(_range == TimetableRange.week ? 'Jump to this week' : 'Jump to this month'),
                    ),
                  ),
                const SizedBox(height: AppSpacing.xs),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    for (final l in TimetableLayer.values)
                      _LayerChip(
                        layer: l,
                        selected: _layers.contains(l),
                        onTap: () => setState(() => _layers.contains(l) ? _layers.remove(l) : _layers.add(l)),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                if (!loading && !failed)
                  Text(
                    '${inRange.length} ${inRange.length == 1 ? 'session' : 'sessions'} · '
                    '${formatDuration(planned)} planned · ${formatDuration(done)} done',
                    style: AppTypography.bodyMd.copyWith(color: AppColors.textSecondary),
                  ),
                const SizedBox(height: AppSpacing.sm),
              ],
            ),
          ),
          Expanded(
            child: failed
                ? LoadError(
                    what: 'your timetable',
                    onRetry: () {
                      for (final w in weekStarts) {
                        ref.invalidate(weekPlanProvider(w));
                      }
                    },
                  )
                : loading
                ? const Center(child: CircularProgressIndicator())
                : _Gantt(
                    key: ValueKey(_range),
                    days: days,
                    rows: rows,
                    range: _range,
                    wakeMinutes: wake,
                    sleepMinutes: _minutesOf(prefs.sleepStart),
                    showSleep: _layers.contains(TimetableLayer.sleep),
                  ),
          ),
        ],
      ),
    );
  }
}

class _LayerChip extends StatelessWidget {
  const _LayerChip({required this.layer, required this.selected, required this.onTap});
  final TimetableLayer layer;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final style = _BarStyle.forLayer(layer);
    return Semantics(
      selected: selected,
      button: true,
      label: '${selected ? 'Hide' : 'Show'} ${layer.label.toLowerCase()}',
      excludeSemantics: true,
      child: Material(
        color: selected ? AppColors.surface : AppColors.canvas,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadii.full,
          side: BorderSide(color: selected ? AppColors.dividerMuted : AppColors.dividerSubtle),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: AppRadii.full,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Opacity(
                    opacity: selected ? 1 : 0.35,
                    child: Container(
                      width: 14,
                      height: 14,
                      decoration: BoxDecoration(color: style.fill, border: style.border, borderRadius: AppRadii.xs),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Text(
                    layer.label,
                    style: AppTypography.labelLg.copyWith(
                      color: selected ? AppColors.textPrimary : AppColors.textTertiary,
                      decoration: selected ? null : TextDecoration.lineThrough,
                    ),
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

class _BarStyle {
  const _BarStyle(this.fill, this.border, this.text);
  final Color fill;
  final Border? border;
  final Color text;

  static _BarStyle forLayer(TimetableLayer l) => switch (l) {
    TimetableLayer.sessions => _BarStyle(
      AppColors.accentSubtle,
      Border.all(color: AppColors.accent),
      AppColors.textPrimary,
    ),
    TimetableLayer.done => _BarStyle(
      AppColors.successSubtle,
      Border.all(color: AppColors.success),
      AppColors.textPrimary,
    ),
    TimetableLayer.fixed => const _BarStyle(AppColors.surfaceElevated, null, AppColors.textPrimary),
    TimetableLayer.sleep => _BarStyle(AppColors.dividerSubtle.withValues(alpha: 0.25), null, AppColors.textTertiary),
  };

  static _BarStyle forBlock(ScheduleBlock b) => switch ((b.kind, b.status)) {
    (BlockKind.fixed, _) => forLayer(TimetableLayer.fixed),
    (_, BlockStatus.completed) => forLayer(TimetableLayer.done),
    (_, BlockStatus.missed) => _BarStyle(
      AppColors.surface,
      Border.all(color: AppColors.dividerMuted),
      AppColors.textTertiary,
    ),
    (_, BlockStatus.current) => _BarStyle(
      AppColors.accentSubtle,
      Border.all(color: AppColors.accent, width: 2),
      AppColors.textPrimary,
    ),
    _ => forLayer(TimetableLayer.sessions),
  };
}

class _Gantt extends StatefulWidget {
  const _Gantt({
    super.key,
    required this.days,
    required this.rows,
    required this.range,
    required this.wakeMinutes,
    required this.sleepMinutes,
    required this.showSleep,
  });

  final List<DateTime> days;
  final Map<DateTime, List<TimelineBar>> rows;
  final TimetableRange range;
  final int wakeMinutes;
  final int sleepMinutes;
  final bool showSleep;

  @override
  State<_Gantt> createState() => _GanttState();
}

class _GanttState extends State<_Gantt> {
  final _tracks = ScrollController();
  final _header = ScrollController();

  static const _labelWidth = 56.0;
  double get _hourWidth => widget.range == TimetableRange.week ? 48 : 36;
  double get _rowHeight => widget.range == TimetableRange.week ? 52 : 30;
  double get _pxPerMin => _hourWidth / 60;

  @override
  void initState() {
    super.initState();
    // The hour header follows the tracks so the time scale never scrolls out of step.
    _tracks.addListener(() {
      if (_header.hasClients) _header.jumpTo(_tracks.offset.clamp(0, _header.position.maxScrollExtent));
    });
    // Open on "now" when it's on screen: an hour before it, so what's next is in view.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_tracks.hasClients) return;
      final now = DateTime.now();
      final since = (now.hour * 60 + now.minute - widget.wakeMinutes) % 1440;
      _tracks.jumpTo(((since - 60) * _pxPerMin).clamp(0, _tracks.position.maxScrollExtent));
    });
  }

  @override
  void dispose() {
    _tracks.dispose();
    _header.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final width = 24 * _hourWidth;
    final today = DateUtils.dateOnly(DateTime.now());
    final labelEvery = widget.range == TimetableRange.week ? 2 : 3;
    final sleepFrom = (widget.sleepMinutes - widget.wakeMinutes) % 1440;

    final header = SizedBox(
      height: 24,
      child: Row(
        children: [
          const SizedBox(width: _labelWidth),
          Expanded(
            child: SingleChildScrollView(
              controller: _header,
              scrollDirection: Axis.horizontal,
              physics: const NeverScrollableScrollPhysics(),
              child: SizedBox(
                width: width,
                child: Stack(
                  children: [
                    for (var h = 0; h < 24; h += labelEvery)
                      Positioned(
                        left: h * _hourWidth + 2,
                        top: 0,
                        child: Text(
                          '${((widget.wakeMinutes ~/ 60 + h) % 24).toString().padLeft(2, '0')}:${(widget.wakeMinutes % 60).toString().padLeft(2, '0')}',
                          style: AppTypography.labelSm.copyWith(
                            color: AppColors.textSecondary,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        header,
        const Divider(height: 1, color: AppColors.dividerSubtle),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.only(bottom: AppSpacing.xxl),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: _labelWidth,
                  child: Column(
                    children: [
                      for (final d in widget.days)
                        _DayLabel(day: d, height: _rowHeight, today: today, range: widget.range),
                    ],
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    controller: _tracks,
                    scrollDirection: Axis.horizontal,
                    child: SizedBox(
                      width: width,
                      child: Column(
                        children: [
                          for (final d in widget.days)
                            SizedBox(
                              height: _rowHeight,
                              child: _Track(
                                bars: widget.rows[d] ?? const [],
                                pxPerMin: _pxPerMin,
                                hourWidth: _hourWidth,
                                compact: widget.range == TimetableRange.month,
                                sleepFrom: widget.showSleep ? sleepFrom : null,
                                nowMin: DateUtils.isSameDay(d, today)
                                    ? DateTime.now().difference(d.add(Duration(minutes: widget.wakeMinutes))).inMinutes
                                    : null,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _DayLabel extends StatelessWidget {
  const _DayLabel({required this.day, required this.height, required this.today, required this.range});
  final DateTime day;
  final double height;
  final DateTime today;
  final TimetableRange range;

  @override
  Widget build(BuildContext context) {
    final isToday = DateUtils.isSameDay(day, today);
    final color = isToday ? AppColors.accent : AppColors.textSecondary;
    final weekend = day.weekday >= DateTime.saturday;
    return Container(
      height: height,
      padding: const EdgeInsets.only(left: AppSpacing.gutter),
      alignment: Alignment.centerLeft,
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.dividerSubtle)),
      ),
      child: range == TimetableRange.week
          ? Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(DateFormat.E().format(day), style: AppTypography.labelSm.copyWith(color: color)),
                Text(
                  '${day.day}',
                  style: AppTypography.labelLg.copyWith(
                    color: isToday ? AppColors.accent : AppColors.textPrimary,
                    fontWeight: isToday ? FontWeight.w700 : FontWeight.w600,
                  ),
                ),
              ],
            )
          : Text(
              '${DateFormat.E().format(day).substring(0, 2)} ${day.day}',
              style: AppTypography.labelSm.copyWith(
                color: isToday ? AppColors.accent : (weekend ? AppColors.textPrimary : color),
                fontWeight: isToday || weekend ? FontWeight.w700 : FontWeight.w500,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
    );
  }
}

class _Track extends StatelessWidget {
  const _Track({
    required this.bars,
    required this.pxPerMin,
    required this.hourWidth,
    required this.compact,
    required this.sleepFrom,
    required this.nowMin,
  });

  final List<TimelineBar> bars;
  final double pxPerMin;
  final double hourWidth;
  final bool compact;
  final int? sleepFrom;
  final int? nowMin;

  @override
  Widget build(BuildContext context) {
    final inset = compact ? 3.0 : 6.0;
    final sleep = _BarStyle.forLayer(TimetableLayer.sleep);
    return DecoratedBox(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.dividerSubtle)),
      ),
      child: Stack(
        clipBehavior: Clip.hardEdge,
        children: [
          for (var h = 1; h < 24; h++)
            Positioned(
              left: h * hourWidth,
              top: 0,
              bottom: 0,
              child: Container(width: 1, color: AppColors.dividerSubtle.withValues(alpha: h.isEven ? 0.6 : 0.3)),
            ),
          if (sleepFrom != null)
            Positioned(
              left: sleepFrom! * pxPerMin,
              right: 0,
              top: 0,
              bottom: 0,
              child: ColoredBox(
                color: sleep.fill,
                child: compact
                    ? null
                    : Padding(
                        padding: const EdgeInsets.only(left: AppSpacing.sm),
                        child: Row(
                          children: [
                            const Icon(Symbols.bedtime, size: 14, color: AppColors.textTertiary),
                            const SizedBox(width: AppSpacing.xs),
                            Text('Sleep', style: AppTypography.labelSm.copyWith(color: AppColors.textTertiary)),
                          ],
                        ),
                      ),
              ),
            ),
          for (final bar in bars)
            Positioned(
              left: bar.startMin * pxPerMin,
              width: ((bar.endMin - bar.startMin) * pxPerMin).clamp(3, double.infinity),
              top: inset,
              bottom: inset,
              // Too narrow for icon + text: the title lives in semantics and the detail sheet.
              child: _Bar(bar: bar, compact: compact || (bar.endMin - bar.startMin) * pxPerMin < 40),
            ),
          if (nowMin != null && nowMin! >= 0 && nowMin! < 1440)
            Positioned(
              left: nowMin! * pxPerMin,
              top: 0,
              bottom: 0,
              child: Container(width: 2, color: AppColors.accent),
            ),
        ],
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.bar, required this.compact});
  final TimelineBar bar;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final b = bar.block;
    final style = _BarStyle.forBlock(b);
    final icon = switch ((b.kind, b.status)) {
      (BlockKind.fixed, _) => Symbols.lock,
      (_, BlockStatus.completed) => Symbols.check_circle,
      (_, BlockStatus.missed) => Symbols.event_busy,
      _ => null,
    };
    return Semantics(
      button: true,
      label: '${b.title}, ${formatTimeRange(b.start, b.end)}, ${_statusLabel(b)}',
      excludeSemantics: true,
      child: Material(
        color: style.fill,
        shape: RoundedRectangleBorder(borderRadius: AppRadii.xs, side: style.border?.top ?? BorderSide.none),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _showBlockDetail(context, b),
          child: compact
              ? const SizedBox.expand()
              : Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Row(
                    children: [
                      if (icon != null) ...[Icon(icon, size: 14, color: style.text), const SizedBox(width: 4)],
                      Expanded(
                        child: Text(
                          b.title,
                          maxLines: 1,
                          overflow: TextOverflow.clip,
                          softWrap: false,
                          style: AppTypography.labelSm.copyWith(color: style.text, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}

String _statusLabel(ScheduleBlock b) => switch ((b.kind, b.status)) {
  (BlockKind.fixed, _) => 'Fixed commitment',
  (_, BlockStatus.completed) => 'Completed',
  (_, BlockStatus.missed) => 'Missed · moved into the rest of your week',
  (_, BlockStatus.current) => 'In progress',
  _ => b.isRescheduled ? 'Rescheduled' : 'Planned',
};

void _showBlockDetail(BuildContext context, ScheduleBlock b) => showKaironSheet<void>(
  context,
  title: b.title,
  intro:
      '${DateFormat('EEEE, MMM d').format(b.start)} · ${formatTimeRange(b.start, b.end)} '
      '(${formatDuration(b.end.difference(b.start))})',
  builder: (sheetCtx) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          Icon(
            switch ((b.kind, b.status)) {
              (BlockKind.fixed, _) => Symbols.lock,
              (_, BlockStatus.completed) => Symbols.check_circle,
              (_, BlockStatus.missed) => Symbols.event_busy,
              _ => Symbols.schedule,
            },
            size: 20,
            color: b.status == BlockStatus.completed ? AppColors.success : AppColors.textSecondary,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(child: Text(_statusLabel(b), style: AppTypography.labelLg)),
        ],
      ),
      if (b.context != null && b.context!.isNotEmpty) ...[
        const SizedBox(height: AppSpacing.md),
        Text(b.context!, style: AppTypography.bodyMd.copyWith(color: AppColors.textSecondary)),
      ],
      if (b.kind == BlockKind.session && (b.taskId ?? b.id) != null) ...[
        const SizedBox(height: AppSpacing.xl),
        FilledButton(
          onPressed: () {
            Navigator.pop(sheetCtx);
            context.push(AppRoutes.taskDetailPath(b.taskId ?? b.id!, branchPrefix: AppRoutes.plan));
          },
          child: const Text('Open task'),
        ),
      ],
    ],
  ),
);
