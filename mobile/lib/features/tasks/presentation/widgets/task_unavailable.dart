import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/workspace_shell.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../shared/widgets/async_states.dart';
import '../../data/task_repository.dart';
import '../../domain/task_models.dart';

/// Detail-screen stand-in while a task loads, when loading failed, or when the task is gone.
class TaskUnavailable extends ConsumerWidget {
  const TaskUnavailable({super.key, required this.taskId, required this.task});

  final String taskId;
  final AsyncValue<TaskDetail?> task;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: const WorkspaceDetailAppBar(breadcrumb: 'Goals'),
      body: Padding(
        padding: const EdgeInsets.all(AppSpacing.gutter),
        child: switch (task) {
          AsyncValue(hasValue: true) => Center(
            child: Text(
              'This task is no longer available.',
              style: AppTypography.bodyLg.copyWith(color: AppColors.textSecondary),
            ),
          ),
          AsyncError() => LoadError(what: 'this task', onRetry: () => ref.invalidate(taskDetailProvider(taskId))),
          _ => const LoadingSkeleton(),
        },
      ),
    );
  }
}
