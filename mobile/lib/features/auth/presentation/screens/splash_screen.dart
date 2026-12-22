import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/routing/app_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../shared/widgets/kairon_wordmark.dart';
import '../../../profile/data/profile_repository.dart';
import '../../data/auth_repository.dart';

/// S01 — brand moment while the app boots; then routes by session and onboarding status.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> with SingleTickerProviderStateMixin {
  static const _phrases = [
    'Preparing your workspace',
    'Calibrating daily rhythm',
    'Aligning focus blocks',
    'Almost ready',
  ];

  // The profile loads while the mark animates, so the splash costs ~0.9 s instead of animation + a round trip.
  late final Future<String> _target = _resolveTarget();

  late final _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))
    ..addStatusListener((status) {
      if (status == AnimationStatus.completed) _route();
    })
    ..forward();

  late final _progress = CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic);

  @override
  void initState() {
    super.initState();
    _target; // start the profile fetch now, in parallel with the animation
  }

  Future<String> _resolveTarget() async {
    if (ref.read(authControllerProvider) == null) return AppRoutes.welcome;
    try {
      final profile = await ref.read(profileRepositoryProvider).fetch().timeout(const Duration(seconds: 10));
      if (!profile.onboardingCompleted) return AppRoutes.onboardingDomains;
    } catch (_) {
      // API unreachable: keep the signed-in user moving; Today works from the cached session.
    }
    return AppRoutes.today;
  }

  Future<void> _route() async {
    final target = await _target;
    if (mounted) context.go(target);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String _phraseFor(double v) =>
      _phrases[v < 0.3
          ? 0
          : v < 0.65
          ? 1
          : v < 0.9
          ? 2
          : 3];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Stack(
          children: [
            Align(
              alignment: const Alignment(0, -0.2),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SvgPicture.asset('assets/logos/kairon_emblem.svg', width: 64, height: 64, excludeFromSemantics: true),
                  const SizedBox(height: 24),
                  KaironWordmark(
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                    descriptorStyle: AppTypography.labelMd.copyWith(
                      letterSpacing: 12 * 0.08,
                      color: AppColors.textSecondary.withValues(alpha: 0.7),
                    ),
                  ),
                ],
              ),
            ),
            Align(
              alignment: const Alignment(0, 0.56),
              child: AnimatedBuilder(
                animation: _progress,
                builder: (context, _) => Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 48,
                      child: ClipRRect(
                        borderRadius: AppRadii.full,
                        child: LinearProgressIndicator(
                          value: _progress.value,
                          minHeight: 2,
                          color: AppColors.accent,
                          backgroundColor: AppColors.surfaceElevated,
                          semanticsLabel: 'Loading',
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _phraseFor(_progress.value),
                      style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
