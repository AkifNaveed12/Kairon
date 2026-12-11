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
import '../../domain/onboarding_models.dart';
import '../controllers/onboarding_controller.dart';
import '../../../../shared/widgets/not_yet_available.dart';
import '../../../schedule/data/calendar_repository.dart';
import '../../../schedule/presentation/commitment_row.dart';
import '../widgets/onboarding_scaffold.dart';
import 'resources_screen.dart';

/// S09 — review everything before the first plan is generated.
class ReviewScreen extends ConsumerWidget {
  const ReviewScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final draft = ref.watch(onboardingControllerProvider);
    final commitments = ref.watch(commitmentsProvider).value ?? const <Commitment>[];
    void edit(String route) => context.push('$route?edit=1');

    return OnboardingScaffold(
      step: 6,
      title: 'Ready to build your plan?',
      intro:
          'Review your setup before Kairon creates your initial plan. '
          'You can adjust anything here or in your workspace later.',
      content: [
        _Section(
          title: 'Goals',
          badge: draft.goals.isEmpty ? null : '${draft.goals.length} Active',
          onEdit: () => edit(AppRoutes.onboardingGoals),
          children: [
            if (draft.goals.isEmpty) const _Empty('No goals yet. Add one so Kairon knows what to plan toward.'),
            for (final g in draft.goals) _GoalSummary(goal: g),
          ],
        ),
        _Section(
          title: 'Roadmap',
          onEdit: () => edit(AppRoutes.onboardingRoadmap),
          children: [
            if (draft.roadmap == null)
              const _Empty('No roadmap yet. Kairon can still plan from your goals.')
            else ...[
              Text(draft.roadmap!.goalTitle ?? 'Your roadmap', style: AppTypography.headlineSm.copyWith(fontSize: 17)),
              const SizedBox(height: AppSpacing.xs),
              Text(
                draft.roadmap!.description,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.bodyMd.copyWith(color: AppColors.textSecondary),
              ),
            ],
          ],
        ),
        _Section(
          title: 'Resources',
          onEdit: () => edit(AppRoutes.onboardingResources),
          children: [
            if (draft.resources.isEmpty) const _Empty('No resources yet.'),
            for (final r in draft.resources) ...[ResourceRow(resource: r), const SizedBox(height: AppSpacing.sm)],
            if (draft.resources.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.xs),
                child: Text(
                  '${draft.resources.length} active ${draft.resources.length == 1 ? 'resource' : 'resources'}'
                  '${draft.roadmap == null ? '' : ' linked to your roadmap'}',
                  style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary),
                ),
              ),
          ],
        ),
        _Section(
          title: 'Fixed Schedule',
          badge: commitments.isEmpty ? null : '${commitments.length} Fixed',
          onEdit: () => edit(AppRoutes.onboardingTimetable),
          children: [
            if (commitments.isEmpty) const _Empty('No fixed commitments added yet.'),
            for (final c in commitments) CommitmentRow(commitment: c),
            const SizedBox(height: AppSpacing.md),
            Text(
              'Kairon plans flexible study sessions around these non-negotiable blocks.',
              style: AppTypography.bodySm.copyWith(fontSize: 13, color: AppColors.textSecondary),
            ),
          ],
        ),
        const OnboardingNote(
          icon: Symbols.verified_user,
          iconColor: AppColors.accent,
          text: 'Nothing is locked. Your schedule adapts dynamically as your availability and deadlines change.',
        ),
      ],
      footer: [
        OnboardingContinueButton(
          label: 'Create my plan',
          onPressed: () => context.push(AppRoutes.onboardingGenerating),
        ),
        const SizedBox(height: AppSpacing.xs),
        // shortcut: drafts persist once the onboarding API exists (PLANNING.md Phase 2).
        TextButton(onPressed: () => showNotYetAvailable(context, 'Saving a draft'), child: const Text('Save as draft')),
      ],
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.onEdit, required this.children, this.badge});

  final String title;
  final String? badge;
  final VoidCallback onEdit;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.lg),
      padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.sm, AppSpacing.sm, AppSpacing.lg),
      decoration: BoxDecoration(color: AppColors.surface, borderRadius: AppRadii.lg, boxShadow: AppElevation.level2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(title, style: AppTypography.headlineMd),
              if (badge != null) ...[
                const SizedBox(width: AppSpacing.sm),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                  decoration: const BoxDecoration(color: AppColors.surfaceElevated, borderRadius: AppRadii.full),
                  child: Text(badge!, style: AppTypography.labelMd.copyWith(color: AppColors.textSecondary)),
                ),
              ],
              const Spacer(),
              TextButton.icon(
                onPressed: onEdit,
                icon: const Icon(Symbols.edit, size: 18),
                label: Text('Edit', semanticsLabel: 'Edit ${title.toLowerCase()}'),
                style: TextButton.styleFrom(foregroundColor: AppColors.textPrimary),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.sm),
            child: DefaultTextStyle.merge(
              style: AppTypography.bodyMd.copyWith(color: AppColors.textSecondary),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
            ),
          ),
        ],
      ),
    );
  }
}

class _GoalSummary extends StatelessWidget {
  const _GoalSummary({required this.goal});
  final GoalDraft goal;

  @override
  Widget build(BuildContext context) {
    final high = goal.priority == GoalPriority.high;
    final meta = [
      goal.priority.label,
      if (goal.targetDate != null) 'Target: ${DateFormat.MMMd().format(goal.targetDate!)}',
      ?goal.category?.shortLabel,
    ].join(' · ');

    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: const BoxDecoration(color: AppColors.canvas, borderRadius: AppRadii.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 8,
            height: 8,
            margin: const EdgeInsets.only(top: 7, right: AppSpacing.md),
            decoration: BoxDecoration(color: high ? AppColors.accent : AppColors.success, shape: BoxShape.circle),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(goal.title, style: AppTypography.labelLg.copyWith(fontSize: 16)),
                const SizedBox(height: 2),
                Text(meta, style: AppTypography.bodyMd.copyWith(color: AppColors.textSecondary)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Text(text, style: AppTypography.bodyMd.copyWith(color: AppColors.textTertiary));
}
