import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/routing/app_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_elevation.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../shared/widgets/kairon_wordmark.dart';

/// S03 — choose a sign-in method.
class AuthScreen extends StatelessWidget {
  const AuthScreen({super.key});

  // shortcut: both methods go straight to onboarding; wire Supabase Auth (Google OAuth + email) in PLANNING.md Phase 2.
  void _continue(BuildContext context) => context.push(AppRoutes.onboardingDomains);

  @override
  Widget build(BuildContext context) {
    final legal = AppTypography.bodyMd.copyWith(color: AppColors.textSecondary, height: 1.45);

    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.gutter),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: IntrinsicHeight(
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          IconButton(
                            onPressed: () => context.canPop() ? context.pop() : context.go(AppRoutes.welcome),
                            icon: const Icon(Symbols.arrow_back, size: 24),
                            tooltip: 'Back',
                          ),
                          const _StatusPill(),
                        ],
                      ),
                    ),
                    const Spacer(),
                    const _LogoTile(),
                    const SizedBox(height: AppSpacing.lg),
                    KaironWordmark(
                      fontSize: 22,
                      descriptorStyle: AppTypography.eyebrow.copyWith(letterSpacing: 11 * 0.1),
                    ),
                    const SizedBox(height: AppSpacing.xxl),
                    Text('Welcome to Kairon', style: AppTypography.headlineLgMobile, textAlign: TextAlign.center),
                    const SizedBox(height: AppSpacing.sm),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 320),
                      child: Text(
                        'Sign in to continue to your calm, adaptive personal planning workspace.',
                        textAlign: TextAlign.center,
                        style: AppTypography.bodyLg.copyWith(color: AppColors.textSecondary, height: 1.45),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xxl),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 340),
                      child: Column(
                        children: [
                          OutlinedButton.icon(
                            onPressed: () => _continue(context),
                            icon: SvgPicture.asset('assets/logos/google_g.svg', width: 20, height: 20),
                            label: const Text('Continue with Google'),
                            style: OutlinedButton.styleFrom(side: BorderSide.none, elevation: 1),
                          ),
                          const _OrDivider(),
                          FilledButton.icon(
                            onPressed: () => _continue(context),
                            icon: const Icon(Symbols.mail, size: 20),
                            label: const Text('Continue with email'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Wrap(
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text('New to Kairon?', style: legal),
                        TextButton(
                          onPressed: () => _continue(context),
                          style: TextButton.styleFrom(
                            foregroundColor: AppColors.accent,
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                          ),
                          child: const Text('Create an account', style: TextStyle(fontWeight: FontWeight.w600)),
                        ),
                      ],
                    ),
                    const Spacer(),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(AppSpacing.xxl, AppSpacing.lg, AppSpacing.xxl, AppSpacing.xxl),
                      // shortcut: Terms/Privacy are styled text until the legal pages exist (required before public launch, IDEA.md §68).
                      child: Text.rich(
                        TextSpan(
                          text: "By continuing, you agree to Kairon's ",
                          children: const [
                            TextSpan(
                              text: 'Terms',
                              style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w500),
                            ),
                            TextSpan(text: ' and '),
                            TextSpan(
                              text: 'Privacy Policy',
                              style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w500),
                            ),
                            TextSpan(text: '.'),
                          ],
                        ),
                        textAlign: TextAlign.center,
                        style: legal,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 5),
      decoration: const BoxDecoration(color: AppColors.surfaceElevated, borderRadius: AppRadii.full),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: const BoxDecoration(color: AppColors.success, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text('ADAPTIVE SPACE', style: AppTypography.eyebrow.copyWith(letterSpacing: 11 * 0.1)),
        ],
      ),
    );
  }
}

/// Small brand mark: dot · bar · accent dot.
class _LogoTile extends StatelessWidget {
  const _LogoTile();

  @override
  Widget build(BuildContext context) {
    Widget mark(double w, double h, Color c) => Container(
      width: w,
      height: h,
      decoration: BoxDecoration(color: c, borderRadius: AppRadii.full),
    );

    return Container(
      width: 56,
      height: 56,
      decoration: BoxDecoration(color: AppColors.surface, borderRadius: AppRadii.md, boxShadow: AppElevation.level2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          mark(10, 10, AppColors.textPrimary),
          const SizedBox(width: 6),
          mark(16, 4, AppColors.textPrimary),
          const SizedBox(width: 6),
          mark(10, 10, AppColors.accent),
        ],
      ),
    );
  }
}

class _OrDivider extends StatelessWidget {
  const _OrDivider();

  @override
  Widget build(BuildContext context) {
    const line = Expanded(child: Divider(color: AppColors.surfaceElevated, height: 1));
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
      child: Row(
        children: [
          line,
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: Text('OR', style: AppTypography.labelMd.copyWith(color: AppColors.textSecondary)),
          ),
          line,
        ],
      ),
    );
  }
}
