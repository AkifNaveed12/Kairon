import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/networking/api_client.dart';

import '../../../../core/routing/app_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_elevation.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../schedule/data/calendar_repository.dart';
import '../../../schedule/presentation/commitment_row.dart';
import '../../../schedule/presentation/commitment_sheet.dart';
import '../../../schedule/presentation/timetable_import_sheet.dart';
import '../widgets/onboarding_scaffold.dart';

/// S05 — step 2: fixed commitments (import or manual).
class TimetableScreen extends ConsumerWidget {
  const TimetableScreen({super.key});

  Future<void> _remove(BuildContext context, WidgetRef ref, Commitment c) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(calendarRepositoryProvider).delete(c.id);
      refreshAfterScheduleChange(ref);
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final commitments = ref.watch(commitmentsProvider);
    final hasAny = commitments.value?.isNotEmpty ?? false;
    // Opened from Settings → Update my plan: a new upload replaces the current timetable.
    final replacing = GoRouterState.of(context).uri.queryParameters['replace'] == '1';
    return OnboardingScaffold(
      step: 2,
      title: 'Let’s start with your schedule.',
      intro: 'Add the things that already have a place in your week. Kairon will plan around them.',
      content: [
        Container(
          padding: const EdgeInsets.all(AppSpacing.xl),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: AppRadii.lg,
            boxShadow: AppElevation.level2,
          ),
          child: Column(
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: const BoxDecoration(color: AppColors.surfaceElevated, borderRadius: AppRadii.md),
                child: const Icon(Symbols.calendar_month, size: 30, color: AppColors.accent),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text('Upload your timetable', style: AppTypography.headlineSm),
              const SizedBox(height: AppSpacing.xs),
              Text('Image, PDF, Excel or CSV', style: AppTypography.bodyMd.copyWith(color: AppColors.textSecondary)),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: () => showTimetableImportSheet(context, replacePrevious: replacing),
                icon: const Icon(Symbols.upload, size: 20),
                label: const Text('Import timetable'),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        OutlinedButton.icon(
          onPressed: () => showCommitmentSheet(context),
          icon: const Icon(Symbols.edit_calendar, size: 20, color: AppColors.textSecondary),
          label: const Text('Add manually'),
          style: OutlinedButton.styleFrom(side: BorderSide.none, elevation: 1),
        ),
        const SizedBox(height: AppSpacing.md),
        ...switch (commitments) {
          AsyncData(:final value) => [
            for (final c in value)
              CommitmentRow(
                commitment: c,
                onRemove: () => _remove(context, ref, c),
                onEdit: () => showCommitmentSheet(context, existing: c),
              ),
            if (value.isNotEmpty) const SizedBox(height: AppSpacing.sm),
          ],
          AsyncError() => [
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.md),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Couldn’t load your commitments. Your data is safe.',
                      style: AppTypography.bodyMd.copyWith(color: AppColors.textSecondary),
                    ),
                  ),
                  TextButton(onPressed: () => ref.invalidate(commitmentsProvider), child: const Text('Retry')),
                ],
              ),
            ),
          ],
          _ => const <Widget>[],
        },
        const OnboardingNote(
          text: 'Classes, work hours, recurring commitments, and anything you can’t move.',
          iconColor: AppColors.accent,
        ),
      ],
      footer: [
        if (hasAny)
          OnboardingContinueButton(onPressed: () => OnboardingScaffold.advance(context, AppRoutes.onboardingRoutine))
        else
          TextButton(
            onPressed: () => OnboardingScaffold.advance(context, AppRoutes.onboardingRoutine),
            child: const Text('Skip for now'),
          ),
        const SizedBox(height: AppSpacing.md),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Symbols.lock, size: 15, color: AppColors.textSecondary),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                'Your schedule stays part of your private Kairon workspace.',
                style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
