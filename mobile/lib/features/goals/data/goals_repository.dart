import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/networking/api_client.dart';
import '../../onboarding/domain/onboarding_models.dart';
import '../domain/goal_models.dart';

/// Server-side goal statuses (planning.md Phase 3). The UI groups `planned` and `paused` as "Planned".
enum GoalLifecycle { active, planned, paused, completed, archived }

abstract interface class GoalsRepository {
  Future<List<GoalItem>> fetchGoals();
  Future<String> createGoal({
    required String title,
    GoalPriority priority = GoalPriority.normal,
    LifeDomain? category,
    DateTime? targetDate,
  });
  Future<void> setStatus(String goalId, GoalLifecycle status);
  Future<void> deleteGoal(String goalId);
}

final goalsRepositoryProvider = Provider<GoalsRepository>((ref) => ApiGoalsRepository(ref.watch(apiClientProvider)));

final goalsProvider = AsyncNotifierProvider<GoalsNotifier, List<GoalItem>>(GoalsNotifier.new);

class GoalsNotifier extends AsyncNotifier<List<GoalItem>> {
  GoalsRepository get _repo => ref.read(goalsRepositoryProvider);

  @override
  Future<List<GoalItem>> build() => ref.watch(goalsRepositoryProvider).fetchGoals();

  /// Runs a server mutation, then reloads; previous goals stay visible while reloading. Errors reach the caller.
  Future<T> _mutate<T>(Future<T> Function() call) async {
    final result = await call();
    ref.invalidateSelf();
    await future;
    return result;
  }

  GoalItem? goalById(String id) => state.value?.where((g) => g.id == id).firstOrNull;

  RoadmapStep? stepById(String goalId, String stepId) =>
      goalById(goalId)?.steps.where((s) => s.id == stepId).firstOrNull;

  Future<String> addGoal({
    required String title,
    GoalPriority priority = GoalPriority.normal,
    LifeDomain? category,
    DateTime? targetDate,
  }) => _mutate(
    () => _repo.createGoal(title: title.trim(), priority: priority, category: category, targetDate: targetDate),
  );

  Future<void> setStatus(String goalId, GoalLifecycle status) => _mutate(() => _repo.setStatus(goalId, status));

  Future<void> deleteGoal(String goalId) => _mutate(() => _repo.deleteGoal(goalId));

  void _edit(GoalItem Function(GoalItem) change, String goalId) {
    final goals = state.value;
    if (goals != null) state = AsyncData([for (final g in goals) g.id == goalId ? change(g) : g]);
  }

  // shortcut: local until roadmap items are persisted (planning.md Phase 4).
  void toggleStepComplete(String goalId, String stepId) => _edit((g) => _completeStepInGoal(g, stepId), goalId);

  GoalItem _completeStepInGoal(GoalItem goal, String stepId) {
    final idx = goal.steps.indexWhere((s) => s.id == stepId);
    if (idx < 0) return goal;
    final target = goal.steps[idx];
    final markingDone = target.status != StepStatus.completed;
    final updatedSteps = <RoadmapStep>[];
    var promotedNext = false;
    for (var i = 0; i < goal.steps.length; i++) {
      final s = goal.steps[i];
      if (i == idx) {
        updatedSteps.add(s.copyWith(status: markingDone ? StepStatus.completed : StepStatus.current));
      } else if (markingDone && !promotedNext && i > idx && s.status == StepStatus.upcoming) {
        promotedNext = true;
        updatedSteps.add(s.copyWith(status: StepStatus.current));
      } else {
        updatedSteps.add(s);
      }
    }
    final nextCurrent = updatedSteps.where((s) => s.status == StepStatus.current).firstOrNull;
    final delta = markingDone ? 1 : -1;
    return goal.copyWith(
      completedSteps: (goal.completedSteps + delta).clamp(0, goal.totalSteps),
      nextStepTitle: nextCurrent?.title ?? goal.nextStepTitle,
      steps: updatedSteps,
    );
  }

  // shortcut: step tasks are local until the tasks API exists (planning.md Phase 7).
  void toggleTask(String goalId, String stepId, String taskId) => _edit(
    (g) => g.copyWith(
      steps: [
        for (final s in g.steps)
          s.id == stepId
              ? s.copyWith(tasks: [for (final t in s.tasks) t.id == taskId ? t.copyWith(completed: !t.completed) : t])
              : s,
      ],
    ),
    goalId,
  );

  // shortcut: step tasks are local until the tasks API exists (planning.md Phase 7).
  void addTaskToStep(String goalId, String stepId, String title) {
    final trimmed = title.trim();
    if (trimmed.isEmpty) return;
    final task = StepTaskItem(
      id: 'task-${DateTime.now().millisecondsSinceEpoch}',
      title: trimmed,
      subtitle: 'Unscheduled · 45 min estimate',
    );
    _edit(
      (g) => g.copyWith(
        steps: [
          for (final s in g.steps) s.id == stepId ? s.copyWith(tasks: [...s.tasks, task]) : s,
        ],
      ),
      goalId,
    );
  }
}

/// Maps an API goal to the UI model. Scheduler-derived fields (sessions, upcoming work) stay empty until Phase 8.
GoalItem goalFromApi(Map<String, dynamic> json) {
  final title = json['title'] as String;
  final target = json['target_date'] as String?;
  final status = switch (json['status'] as String) {
    'active' => GoalStatus.active,
    'completed' => GoalStatus.completed,
    _ => GoalStatus.planned,
  };
  final completedAt = json['completed_at'] as String?;
  return GoalItem(
    id: json['id'] as String,
    title: title,
    shortTitle: title.length > 18 ? '${title.substring(0, 18)}…' : title,
    description: json['description'] as String? ?? '',
    status: status,
    priorityLabel: GoalPriority.values.byName(json['priority'] as String).label,
    targetLabel: target == null ? 'No target date' : 'Target: ${DateFormat.MMMd().format(DateTime.parse(target))}',
    roadmapTitle: title,
    completedSteps: 0,
    totalSteps: 0,
    nextStepTitle: '',
    nextStepStage: '',
    sessionsThisWeek: 0,
    plannedThisWeek: Duration.zero,
    completedDateLabel: completedAt == null ? null : DateFormat.MMMd().format(DateTime.parse(completedAt).toLocal()),
  );
}

class ApiGoalsRepository implements GoalsRepository {
  ApiGoalsRepository(this._api);

  final Dio _api;

  @override
  Future<List<GoalItem>> fetchGoals() => _guard(() async {
    // shortcut: first 100 goals; add paging when someone has more.
    final r = await _api.get<Map<String, dynamic>>('/goals', queryParameters: {'limit': 100});
    return [for (final g in r.data!['items'] as List) goalFromApi(g as Map<String, dynamic>)];
  });

  @override
  Future<String> createGoal({
    required String title,
    GoalPriority priority = GoalPriority.normal,
    LifeDomain? category,
    DateTime? targetDate,
  }) => _guard(() async {
    final r = await _api.post<Map<String, dynamic>>(
      '/goals',
      data: {
        'title': title,
        'priority': priority.name,
        'category': ?category?.name,
        'target_date': ?(targetDate == null ? null : DateFormat('yyyy-MM-dd').format(targetDate)),
      },
    );
    return r.data!['id'] as String;
  });

  @override
  Future<void> setStatus(String goalId, GoalLifecycle status) =>
      _guard(() => _api.patch<void>('/goals/$goalId', data: {'status': status.name}));

  @override
  Future<void> deleteGoal(String goalId) => _guard(() => _api.delete<void>('/goals/$goalId'));

  Future<T> _guard<T>(Future<T> Function() request) async {
    try {
      return await request();
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }
}
