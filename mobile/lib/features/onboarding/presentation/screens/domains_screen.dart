import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/routing/app_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_motion.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../profile/data/profile_repository.dart';
import '../../../schedule/data/calendar_repository.dart';
import '../../domain/onboarding_models.dart';
import '../controllers/onboarding_controller.dart';
import '../widgets/onboarding_scaffold.dart';

/// S04 — step 1: which life domains Kairon should plan for.
class DomainsScreen extends ConsumerWidget {
  const DomainsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(onboardingControllerProvider.select((d) => d.domains));
    final controller = ref.read(onboardingControllerProvider.notifier);

    return OnboardingScaffold(
      step: 1,
      title: 'Let’s make Kairon yours.',
      intro: 'Tell us what matters most to you, and we’ll shape your planning experience around it.',
      content: [
        Text('What do you want to manage with Kairon?', style: AppTypography.headlineSm),
        const SizedBox(height: 2),
        Text('Choose all that apply', style: AppTypography.bodyMd.copyWith(color: AppColors.textSecondary)),
        const SizedBox(height: 14),
        // Plain rows, not a GridView: the scaffold sizes content by intrinsic height.
        for (var i = 0; i < LifeDomain.values.length; i += 2) ...[
          if (i > 0) const SizedBox(height: AppSpacing.md),
          SizedBox(
            height: 126,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (j, domain) in LifeDomain.values.skip(i).take(2).indexed) ...[
                  if (j > 0) const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: _DomainCard(
                      domain: domain,
                      selected: selected.contains(domain),
                      onTap: () => controller.toggleDomain(domain),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
      footer: [
        OnboardingContinueButton(
          onPressed: selected.isEmpty
              ? null
              : () {
                  // Saved in the background; the onboarding draft stays authoritative until submit (Phase 8).
                  final profiles = ref.read(profileRepositoryProvider);
                  profiles.update(domains: [for (final d in selected) d.name]).ignore();
                  deviceTimezone().then((tz) async {
                    if (tz != null) await profiles.update(timezone: tz);
                  }).ignore();
                  OnboardingScaffold.advance(context, AppRoutes.onboardingTimetable);
                },
        ),
        const SizedBox(height: 10),
        Text(
          'You can change these anytime in settings.',
          textAlign: TextAlign.center,
          style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary),
        ),
      ],
    );
  }
}

class _DomainCard extends StatelessWidget {
  const _DomainCard({required this.domain, required this.selected, required this.onTap});

  final LifeDomain domain;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      checked: selected,
      button: true,
      label: domain.label,
      excludeSemantics: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: AppRadii.lg,
          child: AnimatedContainer(
            duration: AppMotion.fast,
            curve: AppMotion.enter,
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(
              color: selected ? AppColors.accentWash : AppColors.surface,
              borderRadius: AppRadii.lg,
              border: Border.all(
                color: selected ? AppColors.accent : AppColors.dividerMuted.withValues(alpha: 0.55),
                width: selected ? 1.5 : 1,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(domain.icon, size: 26, color: selected ? AppColors.accent : AppColors.textSecondary),
                    const Spacer(),
                    if (selected)
                      Container(
                        width: 20,
                        height: 20,
                        decoration: const BoxDecoration(color: AppColors.accent, shape: BoxShape.circle),
                        child: const Icon(Symbols.check, size: 14, weight: 700, color: AppColors.onAccent),
                      ),
                  ],
                ),
                const Spacer(),
                Text(
                  domain.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.labelLg.copyWith(
                    fontSize: 15,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  selected ? 'Active focus' : domain.description,
                  style: AppTypography.labelSm.copyWith(
                    letterSpacing: 0,
                    color: selected ? AppColors.accent : AppColors.textTertiary,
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
