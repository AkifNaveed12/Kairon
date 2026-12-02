import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/routing/app_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_elevation.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../shared/widgets/not_yet_available.dart';
import '../widgets/onboarding_scaffold.dart';

/// S05 — step 2: fixed commitments (import or manual).
class TimetableScreen extends StatelessWidget {
  const TimetableScreen({super.key});

  @override
  Widget build(BuildContext context) {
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
              Text('Image, screenshot, or PDF', style: AppTypography.bodyMd.copyWith(color: AppColors.textSecondary)),
              const SizedBox(height: 20),
              // shortcut: upload + extraction + review is PLANNING.md Phase 14 (needs backend and the Wave 2 review screen).
              FilledButton.icon(
                onPressed: () => showNotYetAvailable(context, 'Timetable import'),
                icon: const Icon(Symbols.upload, size: 20),
                label: const Text('Import timetable'),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        OutlinedButton.icon(
          onPressed: () => showNotYetAvailable(context, 'Manual timetable entry'),
          icon: const Icon(Symbols.edit_calendar, size: 20, color: AppColors.textSecondary),
          label: const Text('Add manually'),
          style: OutlinedButton.styleFrom(side: BorderSide.none, elevation: 1),
        ),
        const SizedBox(height: AppSpacing.md),
        const OnboardingNote(
          text: 'Classes, work hours, recurring commitments, and anything you can’t move.',
          iconColor: AppColors.accent,
        ),
      ],
      footer: [
        TextButton(
          onPressed: () => OnboardingScaffold.advance(context, AppRoutes.onboardingGoals),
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
