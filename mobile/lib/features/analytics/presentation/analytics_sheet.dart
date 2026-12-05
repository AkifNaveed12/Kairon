import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/networking/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radii.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utilities/date_time_utils.dart';
import '../../../shared/widgets/kairon_sheet.dart';
import '../data/analytics_repository.dart';

Future<void> showAnalyticsSheet(BuildContext context) =>
    showKaironSheet<void>(context, title: 'Progress & analytics', builder: (_) => const _AnalyticsSheet());

class _AnalyticsSheet extends ConsumerStatefulWidget {
  const _AnalyticsSheet();

  @override
  ConsumerState<_AnalyticsSheet> createState() => _AnalyticsSheetState();
}

class _AnalyticsSheetState extends ConsumerState<_AnalyticsSheet> {
  int _days = 7;
  bool _busy = false;
  String? _error;

  Future<void> _refresh() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(analyticsRepositoryProvider).refresh();
      ref.invalidate(analyticsOverviewProvider(_days));
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final asyncOverview = ref.watch(analyticsOverviewProvider(_days));
    final data = asyncOverview.value;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: AppSpacing.sm,
          children: [
            for (final d in const [7, 30])
              ChoiceChip(
                label: Text('$d days'),
                selected: _days == d,
                selectedColor: AppColors.accentSubtle,
                onSelected: (_) => setState(() => _days = d),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        if (data == null)
          asyncOverview.hasError
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const FormErrorText('Couldn’t load analytics right now.'),
                    const SizedBox(height: AppSpacing.sm),
                    OutlinedButton.icon(
                      onPressed: () => ref.invalidate(analyticsOverviewProvider(_days)),
                      icon: const Icon(Symbols.refresh, size: 18),
                      label: const Text('Retry'),
                    ),
                  ],
                )
              : const Padding(padding: EdgeInsets.all(AppSpacing.xl), child: Center(child: CircularProgressIndicator()))
        else ...[
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _MetricTile(
                    label: 'Completed vs planned',
                    value: '${formatDuration(Duration(minutes: data.actualMinutes))} / ${formatDuration(Duration(minutes: data.plannedMinutes))}',
                    footnote: data.trendPercent == null
                        ? '${(data.completionRate * 100).round()}% of plan'
                        : '${data.trendPercent! >= 0 ? '+' : ''}${data.trendPercent!.toStringAsFixed(0)}% vs prior ${_days}d',
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: _MetricTile(
                    label: 'Schedule adherence',
                    value: '${(data.scheduleAdherence * 100).round()}%',
                    footnote: '${data.completedSessions} done · ${data.missedSessions} missed · ${data.rescheduledSessions} moved',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          _MetricTile(
            label: 'Available capacity used',
            value: '${(data.utilizationRate * 100).round()}%',
            footnote: '${formatDuration(Duration(minutes: data.actualMinutes))} used of ${formatDuration(Duration(minutes: data.availableMinutes))} open',
          ),
          if (data.daily.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.lg),
            Text('Recent days', style: AppTypography.labelLg),
            const SizedBox(height: AppSpacing.sm),
            for (final day in data.daily.reversed.take(7)) _DayBar(day: day),
          ],
          if (data.goals.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.lg),
            Text('Goals progress', style: AppTypography.labelLg),
            const SizedBox(height: AppSpacing.sm),
            for (final g in data.goals)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: Row(
                  children: [
                    Expanded(child: Text(g.title, style: AppTypography.bodyMd, overflow: TextOverflow.ellipsis)),
                    const SizedBox(width: AppSpacing.sm),
                    Text(
                      '${g.completedTasks}/${g.totalTasks} tasks',
                      style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
          ],
        ],
        if (_error != null) ...[const SizedBox(height: AppSpacing.sm), FormErrorText(_error!)],
        const SizedBox(height: AppSpacing.md),
        OutlinedButton.icon(
          onPressed: _busy ? null : _refresh,
          icon: const Icon(Symbols.refresh, size: 18),
          label: const Text('Recalculate metrics'),
        ),
      ],
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({required this.label, required this.value, required this.footnote});

  final String label;
  final String value;
  final String footnote;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated,
        borderRadius: AppRadii.md,
        border: Border.all(color: AppColors.dividerSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary)),
          const SizedBox(height: 4),
          Text(value, style: AppTypography.headlineSm),
          const SizedBox(height: 2),
          Text(footnote, style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary)),
        ],
      ),
    );
  }
}

class _DayBar extends StatelessWidget {
  const _DayBar({required this.day});
  final DailyMetric day;

  @override
  Widget build(BuildContext context) {
    final denom = day.plannedMinutes > 0 ? day.plannedMinutes : (day.actualMinutes > 0 ? day.actualMinutes : 1);
    final fill = (day.actualMinutes / denom).clamp(0.0, 1.0);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 52),
            child: Text(
              DateFormat.MMMd().format(day.date),
              maxLines: 1,
              softWrap: false,
              style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: ClipRRect(
              borderRadius: AppRadii.sm,
              child: LinearProgressIndicator(
                value: day.actualMinutes == 0 && day.plannedMinutes == 0 ? 0 : fill,
                minHeight: 8,
                backgroundColor: AppColors.surfaceElevated,
                color: AppColors.accent,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 48),
            child: Text(
              '${day.actualMinutes}m',
              maxLines: 1,
              softWrap: false,
              textAlign: TextAlign.end,
              style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary),
            ),
          ),
        ],
      ),
    );
  }
}
