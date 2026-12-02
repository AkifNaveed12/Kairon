import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../app/workspace_shell.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_elevation.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utilities/date_time_utils.dart';
import '../../../../shared/widgets/not_yet_available.dart';
import '../../../plan/data/plan_repository.dart';
import '../../../plan/domain/plan_models.dart';
import '../../../plan/presentation/widgets/schedule_block_card.dart';

/// S12 — the home screen: what matters now, what's next, what changed.
class TodayScreen extends ConsumerStatefulWidget {
  const TodayScreen({super.key});

  @override
  ConsumerState<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends ConsumerState<TodayScreen> {
  bool _changeDismissed = false;

  @override
  Widget build(BuildContext context) {
    final plan = ref.watch(todayPlanProvider);
    // shortcut: these destinations (S13–S21, Wave 2) aren't built yet.
    void notYet(String what) => showNotYetAvailable(context, what);

    return WorkspaceShell(
      tab: WorkspaceTab.today,
      onTabSelected: (t) => t == WorkspaceTab.today ? null : notYet(t.label),
      onNotifications: () => notYet('Notifications'),
      onProfile: () => notYet('Profile'),
      body: RefreshIndicator(
        color: AppColors.accent,
        onRefresh: () => ref.refresh(todayPlanProvider.future),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, AppSpacing.sm, AppSpacing.gutter, AppSpacing.xxl),
          children: [
            _Greeting(onAdd: () => notYet('Quick add')),
            const SizedBox(height: 20),
            ...plan.when(
              loading: () => const [_Skeleton()],
              error: (_, _) => [_LoadError(onRetry: () => ref.invalidate(todayPlanProvider))],
              data: (p) => [
                _DaySummary(day: p.today),
                if (p.change != null && !_changeDismissed) ...[
                  const SizedBox(height: AppSpacing.lg),
                  _ChangeBanner(
                    reason: p.change!,
                    onDetails: () => notYet('Plan change details'),
                    onDismiss: () => setState(() => _changeDismissed = true),
                  ),
                ],
                if (p.today.current case final now?) ...[
                  const SizedBox(height: AppSpacing.lg),
                  _NowCard(block: now, onStart: () => notYet('Focus sessions')),
                ],
                const SizedBox(height: AppSpacing.xl),
                Row(
                  children: [
                    Expanded(child: Text('Today’s Schedule', style: AppTypography.headlineMd)),
                    _Chip(
                      icon: Symbols.edit_calendar,
                      label: 'Something changed?',
                      onTap: () => notYet('Rescheduling'),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                if (p.today.blocks.isEmpty)
                  Text(
                    'Nothing planned today. Enjoy the open time.',
                    style: AppTypography.bodyLg.copyWith(color: AppColors.textSecondary),
                  )
                else
                  DayTimeline(day: p.today),
                const SizedBox(height: AppSpacing.lg),
                _TomorrowCard(day: p.tomorrow, onViewSchedule: () => notYet('Plan')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Greeting extends StatelessWidget {
  const _Greeting({required this.onAdd});
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(greetingFor(now), style: AppTypography.bodyLg.copyWith(color: AppColors.textSecondary)),
              Text('Today', style: AppTypography.headlineLg),
              Text(
                DateFormat.MMMMEEEEd().format(now),
                style: AppTypography.bodyLg.copyWith(fontSize: 17, color: AppColors.textSecondary),
              ),
            ],
          ),
        ),
        Material(
          color: AppColors.surface,
          borderRadius: AppRadii.md,
          elevation: 1,
          shadowColor: AppColors.shadow.withValues(alpha: 0.4),
          child: IconButton(onPressed: onAdd, tooltip: 'Add', icon: const Icon(Symbols.add, size: 26)),
        ),
      ],
    );
  }
}

class _DaySummary extends StatelessWidget {
  const _DaySummary({required this.day});
  final DayPlan day;

  @override
  Widget build(BuildContext context) {
    final total = day.sessions.length;
    final done = day.completedSessions;
    return _Card(
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '$total planned ${total == 1 ? 'session' : 'sessions'} · ${formatDuration(day.plannedTime)}',
                  style: AppTypography.labelLg.copyWith(fontSize: 15),
                ),
              ),
              Text('$done of $total completed', style: AppTypography.labelLg.copyWith(fontSize: 15)),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          ClipRRect(
            borderRadius: AppRadii.full,
            child: LinearProgressIndicator(
              value: total == 0 ? 0 : done / total,
              minHeight: 6,
              color: AppColors.accent,
              backgroundColor: AppColors.surfaceElevated,
              semanticsLabel: 'Sessions completed',
            ),
          ),
        ],
      ),
    );
  }
}

class _ChangeBanner extends StatelessWidget {
  const _ChangeBanner({required this.reason, required this.onDetails, required this.onDismiss});
  final String reason;
  final VoidCallback onDetails;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.md, AppSpacing.xs, AppSpacing.md),
      decoration: const BoxDecoration(color: AppColors.surfaceElevated, borderRadius: AppRadii.lg),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 2),
            child: Icon(Symbols.tune, size: 22, color: AppColors.textSecondary),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  const TextSpan(
                    text: 'Plan updated',
                    style: TextStyle(fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                  ),
                  TextSpan(text: ' · $reason'),
                ],
              ),
              style: AppTypography.bodyMd.copyWith(fontSize: 15, height: 1.45, color: AppColors.textSecondary),
            ),
          ),
          TextButton(
            onPressed: onDetails,
            style: TextButton.styleFrom(foregroundColor: AppColors.accent, padding: EdgeInsets.zero),
            child: const Text('Details'),
          ),
          IconButton(onPressed: onDismiss, tooltip: 'Dismiss', icon: const Icon(Symbols.close, size: 20)),
        ],
      ),
    );
  }
}

class _NowCard extends StatelessWidget {
  const _NowCard({required this.block, required this.onStart});
  final ScheduleBlock block;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final time = '${formatTimeRange(block.start, block.end)} (${formatDuration(block.duration)})'.toUpperCase();
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: AppColors.surface, borderRadius: AppRadii.lg, boxShadow: AppElevation.level2),
      child: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, AppSpacing.lg, AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: const BoxDecoration(color: AppColors.accent, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        'NOW · $time',
                        style: AppTypography.labelLg.copyWith(color: AppColors.accent, letterSpacing: 0.6),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                      decoration: const BoxDecoration(color: AppColors.surfaceElevated, borderRadius: AppRadii.full),
                      child: Text('Focused', style: AppTypography.labelMd),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Text(block.title, style: AppTypography.headlineMd.copyWith(fontSize: 23)),
                if (block.context != null) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(block.context!, style: AppTypography.bodyLg.copyWith(color: AppColors.textSecondary)),
                ],
                if (block.resource != null) ...[
                  const SizedBox(height: AppSpacing.md),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 6),
                    decoration: const BoxDecoration(color: AppColors.surfaceElevated, borderRadius: AppRadii.sm),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Symbols.menu_book, size: 18, color: AppColors.textSecondary),
                        const SizedBox(width: 6),
                        Text(block.resource!, style: AppTypography.labelLg),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.md),
                FilledButton.icon(
                  onPressed: onStart,
                  icon: const Icon(Symbols.play_arrow, size: 22, fill: 1),
                  label: const Text('Start session'),
                ),
              ],
            ),
          ),
          const Positioned(left: 0, top: 0, bottom: 0, width: 4, child: ColoredBox(color: AppColors.accent)),
        ],
      ),
    );
  }
}

class _TomorrowCard extends StatelessWidget {
  const _TomorrowCard({required this.day, required this.onViewSchedule});
  final DayPlan day;
  final VoidCallback onViewSchedule;

  @override
  Widget build(BuildContext context) {
    final n = day.sessions.length;
    return _Card(
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'TOMORROW · ${DateFormat('EEEE, MMM d').format(day.date).toUpperCase()}',
                  style: AppTypography.labelMd.copyWith(color: AppColors.textSecondary, letterSpacing: 0.8),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  '$n ${n == 1 ? 'session' : 'sessions'} · ${formatDuration(day.plannedTime)} planned',
                  style: AppTypography.bodyLg.copyWith(fontSize: 17, fontWeight: FontWeight.w500),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: onViewSchedule,
            style: TextButton.styleFrom(foregroundColor: AppColors.accent),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [Text('View schedule'), SizedBox(width: 4), Icon(Symbols.arrow_forward, size: 18)],
            ),
          ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surfaceElevated,
      borderRadius: AppRadii.full,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadii.full,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 18, color: AppColors.textSecondary),
              const SizedBox(width: 6),
              Text(label, style: AppTypography.labelLg),
            ],
          ),
        ),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(AppSpacing.lg),
    decoration: BoxDecoration(color: AppColors.surface, borderRadius: AppRadii.lg, boxShadow: AppElevation.level2),
    child: child,
  );
}

/// Content-shaped placeholders while today's plan loads (DESIGN.md §9.11).
class _Skeleton extends StatelessWidget {
  const _Skeleton();

  @override
  Widget build(BuildContext context) {
    Widget box(double h) => Container(
      height: h,
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      decoration: BoxDecoration(color: AppColors.surfaceElevated.withValues(alpha: 0.6), borderRadius: AppRadii.lg),
    );
    return Semantics(
      label: 'Loading today’s plan',
      child: Column(children: [box(72), box(210), box(88), box(88)]),
    );
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.onRetry});
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxl),
      child: Column(
        children: [
          Text('Couldn’t load today’s plan', style: AppTypography.headlineSm),
          const SizedBox(height: AppSpacing.xs),
          Text('Your data is safe. Try again.', style: AppTypography.bodyLg.copyWith(color: AppColors.textSecondary)),
          const SizedBox(height: AppSpacing.lg),
          OutlinedButton(onPressed: onRetry, child: const Text('Retry')),
        ],
      ),
    );
  }
}
