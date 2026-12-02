import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/routing/app_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_elevation.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../shared/widgets/kairon_wordmark.dart';
import '../../../plan/data/plan_repository.dart';
import '../../../plan/domain/plan_models.dart';
import '../../domain/onboarding_models.dart';
import '../controllers/onboarding_controller.dart';

/// S10 — first plan generation. Stages mirror the real job phases.
class GeneratingScreen extends ConsumerStatefulWidget {
  const GeneratingScreen({super.key});

  @override
  ConsumerState<GeneratingScreen> createState() => _GeneratingScreenState();
}

class _GeneratingScreenState extends ConsumerState<GeneratingScreen> {
  late final OnboardingDraft _draft = ref.read(onboardingControllerProvider);
  StreamSubscription<GenerationProgress>? _job;
  GenerationStage _stage = GenerationStage.values.first;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _start();
  }

  void _start() {
    _job?.cancel();
    setState(() => _error = null);
    _job = ref.read(planRepositoryProvider).generate(_draft).listen((p) {
      if (!mounted) return;
      if (p.plan != null) {
        context.pushReplacement(AppRoutes.onboardingPlanReview, extra: p.plan);
      } else {
        setState(() => _stage = p.stage);
      }
    }, onError: (Object e) => mounted ? setState(() => _error = e) : null);
  }

  @override
  void dispose() {
    _job?.cancel();
    super.dispose();
  }

  Future<void> _confirmCancel() async {
    final exit = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Pause plan creation?', style: AppTypography.headlineSm),
        content: Text(
          'Your setup is kept. You can return and create your plan whenever you’re ready.',
          style: AppTypography.bodyMd.copyWith(color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Exit to setup')),
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            style: TextButton.styleFrom(foregroundColor: AppColors.accent),
            child: const Text('Keep building'),
          ),
        ],
      ),
    );
    if (exit == true && mounted) context.pop();
  }

  String get _considering {
    String n(int count, String one) => '$count $one${count == 1 ? '' : 's'}';
    return [
      n(_draft.goals.length, 'goal'),
      if (_draft.roadmap != null) '1 roadmap',
      n(_draft.resources.length, 'resource'),
    ].join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) => didPop ? null : _confirmCancel(),
      child: Scaffold(
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, 40, AppSpacing.gutter, AppSpacing.xl),
            child: Column(
              children: [
                KaironWordmark(
                  fontSize: 22,
                  descriptorGap: 8,
                  descriptorStyle: AppTypography.eyebrow.copyWith(letterSpacing: 11 * 0.3),
                ),
                const SizedBox(height: AppSpacing.xxl),
                Text('Building your plan', style: AppTypography.headlineLgMobile.copyWith(fontSize: 28)),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Kairon is turning your goals, schedule, and roadmap into a realistic plan.',
                  textAlign: TextAlign.center,
                  style: AppTypography.bodyLg.copyWith(color: AppColors.textSecondary),
                ),
                const SizedBox(height: AppSpacing.xxl),
                Container(
                  padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 20, AppSpacing.lg, AppSpacing.lg),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: AppRadii.lg,
                    boxShadow: AppElevation.level2,
                  ),
                  child: Column(
                    children: [
                      for (final s in GenerationStage.values)
                        _StageRow(
                          stage: s,
                          state: s.index < _stage.index
                              ? _StageState.done
                              : s == _stage
                              ? _StageState.active
                              : _StageState.pending,
                          isLast: s == GenerationStage.values.last,
                          detail: s == GenerationStage.goals && _draft.goals.isNotEmpty
                              ? '${_draft.goals.length} active ${_draft.goals.length == 1 ? 'priority' : 'priorities'} verified'
                              : s.detail,
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
                  decoration: const BoxDecoration(color: AppColors.surfaceElevated, borderRadius: AppRadii.full),
                  child: Row(
                    children: [
                      const Icon(Symbols.rule_settings, size: 18, color: AppColors.textSecondary),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          'Considering: $_considering',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.bodyMd.copyWith(color: AppColors.textSecondary),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.xxl),
                if (_error != null) ...[
                  Text(
                    'Couldn’t build your plan. Your setup is safe.',
                    textAlign: TextAlign.center,
                    style: AppTypography.bodyLg.copyWith(color: AppColors.error),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  FilledButton(onPressed: _start, child: const Text('Try again')),
                ] else ...[
                  Text(
                    '“Your plan is built around your life, not the other way around.”',
                    textAlign: TextAlign.center,
                    style: AppTypography.bodyLg.copyWith(fontStyle: FontStyle.italic, color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: AppColors.accent.withValues(alpha: 0.6),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Text(
                        'This usually takes just a few seconds.',
                        style: AppTypography.bodyMd.copyWith(color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: AppSpacing.md),
                TextButton(onPressed: _confirmCancel, child: const Text('Cancel setup')),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

enum _StageState { done, active, pending }

class _StageRow extends StatelessWidget {
  const _StageRow({required this.stage, required this.state, required this.isLast, required this.detail});

  final GenerationStage stage;
  final _StageState state;
  final bool isLast;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final pending = state == _StageState.pending;
    final node = switch (state) {
      _StageState.done => Container(
        width: 26,
        height: 26,
        decoration: const BoxDecoration(color: AppColors.success, shape: BoxShape.circle),
        child: const Icon(Symbols.check, size: 16, weight: 700, color: AppColors.onAccent),
      ),
      _StageState.active => Container(
        width: 26,
        height: 26,
        decoration: const BoxDecoration(color: AppColors.accent, shape: BoxShape.circle),
        child: Center(
          child: Container(
            width: 8,
            height: 8,
            decoration: const BoxDecoration(color: AppColors.onAccent, shape: BoxShape.circle),
          ),
        ),
      ),
      _StageState.pending => Container(
        width: 26,
        height: 26,
        decoration: const BoxDecoration(color: AppColors.surfaceElevated, shape: BoxShape.circle),
        child: Center(
          child: Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: AppColors.dividerMuted.withValues(alpha: 0.6), shape: BoxShape.circle),
          ),
        ),
      ),
    };

    return Semantics(
      label: '${stage.title}, ${state.name}',
      excludeSemantics: true,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Column(
              children: [
                node,
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.symmetric(vertical: 2),
                      color: state == _StageState.done
                          ? AppColors.success.withValues(alpha: 0.4)
                          : AppColors.surfaceElevated,
                    ),
                  ),
              ],
            ),
            const SizedBox(width: AppSpacing.lg),
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(bottom: isLast ? 0 : 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      stage.title,
                      style: AppTypography.bodyLg.copyWith(
                        fontSize: 17,
                        fontWeight: FontWeight.w500,
                        color: pending ? AppColors.textTertiary : AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      detail,
                      style: AppTypography.bodyMd.copyWith(
                        color: switch (state) {
                          _StageState.active => AppColors.accent,
                          _StageState.pending => AppColors.textTertiary,
                          _StageState.done => AppColors.textSecondary,
                        },
                      ),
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
