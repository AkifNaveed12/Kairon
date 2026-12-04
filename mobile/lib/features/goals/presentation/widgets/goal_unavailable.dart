import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/workspace_shell.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../shared/widgets/async_states.dart';
import '../../data/goals_repository.dart';
import '../../domain/goal_models.dart';

/// Detail-screen stand-in while goals load, when loading failed, or when the goal is gone (archived/deleted).
class GoalUnavailable extends ConsumerWidget {
  const GoalUnavailable({super.key, required this.goals});
  final AsyncValue<List<GoalItem>> goals;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: const WorkspaceDetailAppBar(breadcrumb: 'Roadmaps'),
      body: Padding(
        padding: const EdgeInsets.all(AppSpacing.gutter),
        child: switch (goals) {
          AsyncValue(hasValue: true) => Center(
            child: Text(
              'This goal is no longer available.',
              style: AppTypography.bodyLg.copyWith(color: AppColors.textSecondary),
            ),
          ),
          AsyncError() => LoadError(what: 'this goal', onRetry: () => ref.invalidate(goalsProvider)),
          _ => const LoadingSkeleton(),
        },
      ),
    );
  }
}
