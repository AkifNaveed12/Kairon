import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/routing/app_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_elevation.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utilities/date_time_utils.dart';
import '../../../goals/data/goals_repository.dart';
import '../../../plan/data/plan_repository.dart';
import '../../../plan/domain/plan_models.dart';
import '../../../tasks/data/task_repository.dart';
import '../../../plan/presentation/widgets/day_strip.dart';
import '../../../plan/presentation/widgets/reschedule_sheet.dart';
import '../../../plan/presentation/widgets/schedule_block_card.dart';
import '../widgets/onboarding_scaffold.dart';

/// S11 — the freshly generated week, before the user accepts it.
class PlanReviewScreen extends ConsumerStatefulWidget {
  const PlanReviewScreen({super.key, required this.plan});

  final WeekPlan plan;

  @override
  ConsumerState<PlanReviewScreen> createState() => _PlanReviewScreenState();
}

class _PlanReviewScreenState extends ConsumerState<PlanReviewScreen> {
  late int _selected = _todayIndex();

  int _todayIndex() {
    final now = DateTime.now();
    final i = widget.plan.days.indexWhere((d) => DateUtils.isSameDay(d.date, now));
    return i < 0 ? 0 : i;
  }

  @override
  Widget build(BuildContext context) {
    final plan = widget.plan;
    final day = plan.days[_selected];
    final sessions = day.sessions.length;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.canvas,
        surfaceTintColor: Colors.transparent,
        titleSpacing: 0,
        leading: IconButton(
          onPressed: () => context.pop(),
          icon: const Icon(Symbols.arrow_back, size: 24),
          tooltip: 'Back',
        ),
        title: Text('Initial plan', style: AppTypography.headlineSm.copyWith(fontSize: 20)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, AppSpacing.sm, AppSpacing.gutter, AppSpacing.xl),
        children: [
          Text('Your plan is ready', style: AppTypography.headlineLgMobile.copyWith(fontSize: 28)),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Kairon built a realistic plan around your goals, schedule, and available energy windows.',
            style: AppTypography.bodyLg.copyWith(color: AppColors.textSecondary, height: 1.45),
          ),
          const SizedBox(height: 20),
          const OnboardingNote(
            iconColor: AppColors.accent,
            text:
                'Built around your schedule · Fixed commitments protected, available evening and weekend time '
                'allocated to active goals.',
          ),
          const SizedBox(height: AppSpacing.lg),
          Container(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: AppRadii.lg,
              boxShadow: AppElevation.level2,
            ),
            child: IntrinsicHeight(
              child: Row(
                children: [
                  _Stat(value: '${plan.sessionCount}', label: 'This week'),
                  const VerticalDivider(color: AppColors.dividerSubtle, width: 1),
                  _Stat(value: formatDuration(plan.plannedTime), label: 'Planned time'),
                  const VerticalDivider(color: AppColors.dividerSubtle, width: 1),
                  _Stat(value: '${plan.activeGoals}', label: 'Active focus'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          DayStrip(
            days: [for (final d in plan.days) d.date],
            selected: _selected,
            onSelected: (i) => setState(() => _selected = i),
          ),
          const SizedBox(height: AppSpacing.xl),
          Row(
            children: [
              Expanded(
                child: Text(
                  '${DateFormat.EEEE().format(day.date).toUpperCase()} TIMELINE',
                  style: AppTypography.labelLg.copyWith(letterSpacing: 1, color: AppColors.textSecondary),
                ),
              ),
              Text(
                '$sessions ${sessions == 1 ? 'session' : 'sessions'} · ${formatDuration(day.plannedTime)} planned',
                style: AppTypography.bodyMd.copyWith(color: AppColors.textSecondary),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          DayTimeline(day: day),
          const SizedBox(height: AppSpacing.xxl),
          FilledButton(
            // Onboarding is done server-side in POST /onboarding/complete; refresh workspace providers and enter Today.
            onPressed: () {
              ref
                ..invalidate(goalsProvider)
                ..invalidate(tasksProvider)
                ..invalidate(todayPlanProvider)
                ..invalidate(weekPlanProvider);
              context.go(AppRoutes.today);
            },
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [Text('Use this plan'), SizedBox(width: 6), Icon(Symbols.arrow_forward, size: 20)],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          OutlinedButton(
            onPressed: () async {
              final router = GoRouter.of(context);
              final changed = await showHorizonRescheduleSheet(
                context,
                ref,
                weekStart: startOfWeek(DateTime.now()),
                planningVersion: widget.plan.planningVersion,
                title: 'Adjust initial plan',
              );
              if (changed && mounted) {
                ref.invalidate(todayPlanProvider);
                ref.invalidate(weekPlanProvider);
                router.go(AppRoutes.today);
              }
            },
            style: OutlinedButton.styleFrom(side: BorderSide.none, elevation: 1),
            child: const Text('Adjust plan'),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'You can adjust, move, or reschedule sessions anytime in your workspace.',
            textAlign: TextAlign.center,
            style: AppTypography.bodyMd.copyWith(color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label});
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(value, style: AppTypography.headlineMd),
          const SizedBox(height: 2),
          Text(label, style: AppTypography.bodyMd.copyWith(color: AppColors.textSecondary)),
        ],
      ),
    );
  }
}
