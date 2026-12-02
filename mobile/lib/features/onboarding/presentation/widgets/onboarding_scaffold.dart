import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../shared/widgets/kairon_wordmark.dart';

/// Shared chrome for onboarding steps S04–S08 (DESIGN.md §9.2.3):
/// back + lockup, 5-segment progress, title/intro, content, footer at the bottom.
class OnboardingScaffold extends StatelessWidget {
  const OnboardingScaffold({
    super.key,
    required this.step,
    required this.title,
    required this.intro,
    required this.content,
    required this.footer,
  });

  static const totalSteps = 5;

  final int step;
  final String title;
  final String intro;
  final List<Widget> content;
  final List<Widget> footer;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.gutter),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const _Header(),
              const SizedBox(height: AppSpacing.md),
              _StepProgress(step: step),
              const SizedBox(height: 28),
              Text(title, style: AppTypography.headlineLgMobile.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: AppSpacing.sm),
              Text(intro, style: AppTypography.bodyLg.copyWith(color: AppColors.textSecondary, height: 1.45)),
              const SizedBox(height: AppSpacing.xl),
              ...content,
              const SizedBox(height: 40),
              ...footer,
              const SizedBox(height: AppSpacing.xl),
            ],
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.sm),
      child: Row(
        children: [
          IconButton(
            onPressed: () => context.pop(),
            icon: const Icon(Symbols.arrow_back, size: 24),
            tooltip: 'Back',
            style: IconButton.styleFrom(padding: EdgeInsets.zero, alignment: Alignment.centerLeft),
          ),
          Expanded(
            child: KaironWordmark(
              fontSize: 18,
              descriptorGap: 2,
              descriptorStyle: AppTypography.eyebrow.copyWith(fontSize: 9, letterSpacing: 9 * 0.14),
            ),
          ),
          const SizedBox(width: 48),
        ],
      ),
    );
  }
}

class _StepProgress extends StatelessWidget {
  const _StepProgress({required this.step});
  final int step;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Step $step of ${OnboardingScaffold.totalSteps}',
      child: Row(
        children: [
          for (var i = 1; i <= OnboardingScaffold.totalSteps; i++) ...[
            if (i > 1) const SizedBox(width: 6),
            Expanded(
              child: Container(
                height: 4,
                decoration: BoxDecoration(
                  color: i <= step ? AppColors.accent : AppColors.dividerMuted.withValues(alpha: 0.6),
                  borderRadius: AppRadii.full,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Primary CTA used at the bottom of every onboarding step.
class OnboardingContinueButton extends StatelessWidget {
  const OnboardingContinueButton({super.key, required this.onPressed, this.label = 'Continue'});
  final VoidCallback? onPressed;
  final String label;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: onPressed,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [Text(label), const SizedBox(width: 6), const Icon(Symbols.arrow_forward, size: 20)],
      ),
    );
  }
}

/// Neutral callout with a leading info icon (S05, S06).
class OnboardingNote extends StatelessWidget {
  const OnboardingNote({super.key, required this.text, this.iconColor = AppColors.textSecondary});
  final String text;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
      decoration: const BoxDecoration(color: AppColors.surfaceElevated, borderRadius: AppRadii.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(Symbols.info, size: 18, color: iconColor),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: AppTypography.bodySm.copyWith(fontSize: 13, color: AppColors.textSecondary, height: 1.55),
            ),
          ),
        ],
      ),
    );
  }
}

/// shortcut: stands in for steps whose backend or next screen isn't built yet; remove as each lands.
void showNotYetAvailable(BuildContext context, String what) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text('$what isn’t available yet.')));
}
