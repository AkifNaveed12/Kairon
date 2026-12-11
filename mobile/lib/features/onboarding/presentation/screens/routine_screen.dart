import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/networking/api_client.dart';
import '../../../../core/routing/app_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../shared/widgets/async_states.dart';
import '../../../../shared/widgets/kairon_sheet.dart';
import '../../../profile/data/profile_repository.dart';
import '../../../schedule/data/calendar_repository.dart';
import '../../../schedule/presentation/commitment_row.dart';
import '../../../schedule/presentation/commitment_sheet.dart';
import '../widgets/onboarding_scaffold.dart';

const _everyDay = {1, 2, 3, 4, 5, 6, 7};

/// Common routines, opened pre-filled so adding "dinner" is two taps, not a form.
final _suggestions = <CommitmentPreset>[
  (
    title: 'Dinner',
    days: _everyDay,
    start: const TimeOfDay(hour: 20, minute: 0),
    end: const TimeOfDay(hour: 20, minute: 30),
  ),
  (
    title: 'Call family',
    days: _everyDay,
    start: const TimeOfDay(hour: 20, minute: 30),
    end: const TimeOfDay(hour: 21, minute: 0),
  ),
  (
    title: 'Gym',
    days: const {1, 3, 5},
    start: const TimeOfDay(hour: 18, minute: 0),
    end: const TimeOfDay(hour: 19, minute: 0),
  ),
  (
    title: 'Lunch',
    days: _everyDay,
    start: const TimeOfDay(hour: 13, minute: 0),
    end: const TimeOfDay(hour: 13, minute: 30),
  ),
  (
    title: 'Personal time',
    days: _everyDay,
    start: const TimeOfDay(hour: 21, minute: 0),
    end: const TimeOfDay(hour: 23, minute: 0),
  ),
];

/// Onboarding step 3: the daily routines and sleep window Kairon must plan around.
class RoutineScreen extends ConsumerStatefulWidget {
  const RoutineScreen({super.key});

  @override
  ConsumerState<RoutineScreen> createState() => _RoutineScreenState();
}

class _RoutineScreenState extends ConsumerState<RoutineScreen> {
  PlanningPreferences? _prefs; // null until the profile loads; edits start from the saved values
  bool _saving = false;

  PlanningPreferences get _current =>
      _prefs ?? ref.read(profileProvider).value?.preferences ?? const PlanningPreferences();

  Future<void> _pickTime({required bool bedtime}) async {
    final value = bedtime ? _current.sleepStart : _current.sleepEnd;
    final parts = value.split(':');
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: int.parse(parts[0]), minute: int.parse(parts[1])),
      helpText: bedtime ? 'Latest bedtime' : 'Wake up',
      builder: (ctx, child) =>
          MediaQuery(data: MediaQuery.of(ctx).copyWith(alwaysUse24HourFormat: true), child: child!),
    );
    if (picked == null) return;
    final hhmm = '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
    setState(() => _prefs = bedtime ? _current.copyWith(sleepStart: hhmm) : _current.copyWith(sleepEnd: hhmm));
  }

  Future<void> _remove(Commitment c) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(calendarRepositoryProvider).delete(c.id);
      refreshAfterScheduleChange(ref);
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _continue() async {
    final next = _prefs;
    if (next != null) {
      setState(() => _saving = true);
      final ok = await runGuarded(context, () async {
        await ref.read(profileRepositoryProvider).update(preferences: next);
        ref.invalidate(profileProvider);
        refreshAfterScheduleChange(ref); // the server re-planned around the new sleep window
      });
      if (!mounted) return;
      setState(() => _saving = false);
      if (!ok) return;
    }
    if (mounted) OnboardingScaffold.advance(context, AppRoutes.onboardingGoals);
  }

  @override
  Widget build(BuildContext context) {
    final prefs = _prefs ?? ref.watch(profileProvider).value?.preferences ?? const PlanningPreferences();
    // Routines are the commitments that repeat on (almost) every day; classes stay on the timetable step.
    final routines = (ref.watch(commitmentsProvider).value ?? const <Commitment>[])
        .where((c) => (c.weekdays?.length ?? 0) >= 3 && c.endAt.difference(c.startAt).inMinutes <= 180)
        .toList();
    final added = {for (final r in routines) r.title.toLowerCase()};

    return OnboardingScaffold(
      step: 3,
      title: 'Your daily rhythm.',
      intro: 'Meals, family time, the gym: Kairon keeps these free, and plans around your sleep.',
      content: [
        Text('Sleep', style: AppTypography.headlineSm),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: [
            Expanded(
              child: _TimeButton(
                icon: Symbols.bedtime,
                label: 'Latest bedtime',
                value: prefs.sleepStart,
                onTap: () => _pickTime(bedtime: true),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: _TimeButton(
                icon: Symbols.wb_sunny,
                label: 'Wake up',
                value: prefs.sleepEnd,
                onTap: () => _pickTime(bedtime: false),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        const FieldLabel('If a weekly goal falls behind, plan past bedtime by'),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            for (final mins in const [0, 30, 60])
              SheetChoiceChip(
                label: mins == 0 ? 'Never' : (mins == 60 ? 'Up to 1 h' : 'Up to ${mins}m'),
                selected: prefs.maxSleepDelayMinutes == mins,
                onTap: () => setState(() => _prefs = prefs.copyWith(maxSleepDelayMinutes: mins)),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.xxl),
        Text('Daily routines', style: AppTypography.headlineSm),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Tap one to adjust its time, or add your own.',
          style: AppTypography.bodyMd.copyWith(color: AppColors.textSecondary),
        ),
        const SizedBox(height: AppSpacing.md),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            for (final s in _suggestions)
              if (!added.contains(s.title.toLowerCase()))
                ActionChip(
                  avatar: const Icon(Symbols.add, size: 18),
                  label: Text(s.title),
                  onPressed: () => showCommitmentSheet(context, preset: s, routine: true),
                ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        for (final r in routines)
          CommitmentRow(
            commitment: r,
            onRemove: () => _remove(r),
            onEdit: () => showCommitmentSheet(context, existing: r, routine: true),
          ),
        OutlinedButton.icon(
          onPressed: () => showCommitmentSheet(context, routine: true),
          icon: const Icon(Symbols.add, size: 20),
          label: const Text('Add another routine'),
        ),
        const SizedBox(height: AppSpacing.lg),
        const OnboardingNote(
          text: 'Weekends with no routines stay open, so Kairon can catch up there when a weekday slips.',
        ),
      ],
      footer: [
        OnboardingContinueButton(onPressed: _saving ? null : _continue),
        const SizedBox(height: AppSpacing.xs),
        TextButton(
          onPressed: _saving ? null : () => OnboardingScaffold.advance(context, AppRoutes.onboardingGoals),
          child: const Text('Skip for now'),
        ),
      ],
    );
  }
}

class _TimeButton extends StatelessWidget {
  const _TimeButton({required this.icon, required this.label, required this.value, required this.onTap});

  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: '$label $value',
    excludeSemantics: true,
    child: OutlinedButton(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 64),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
        alignment: Alignment.centerLeft,
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: AppColors.textSecondary),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(label, style: AppTypography.labelSm.copyWith(color: AppColors.textSecondary)),
                Text(value, style: AppTypography.headlineSm.copyWith(color: AppColors.textPrimary)),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
