import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/networking/api_client.dart';
import '../../onboarding/domain/onboarding_models.dart';
import '../../tasks/data/task_repository.dart';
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
    int? weeklyTargetMinutes,
  });
  Future<void> setStatus(String goalId, GoalLifecycle status);
  Future<void> updateGoal(String goalId, GoalEdit edit);
  Future<List<GoalItem>> fetchArchivedGoals();
  Future<void> deleteGoal(String goalId);

  /// Returns the new roadmap id.
  Future<String> createRoadmap({required String goalId, required String title, String? description});
  Future<void> updateRoadmap({required String roadmapId, String? title, String? description});
  Future<void> deleteRoadmap(String roadmapId);
  Future<void> addStep(String roadmapId, StepInput step);
  Future<void> updateStep(String roadmapId, String stepId, StepInput step);
  Future<void> setStepProgress(String roadmapId, String stepId, StepProgress progress);
  Future<void> deleteStep(String roadmapId, String stepId);
  Future<void> createStepTask({required String goalId, required String stepId, required String title});
  Future<void> toggleStepTask({required String taskId, required bool completed, int actualMinutes = 0});

  /// Saves a resource linked to a goal and/or one of its steps; returns its id.
  Future<String> addResource(ResourceInput resource);
  Future<void> deleteResource(String resourceId);
}

/// What the edit-goal sheet saves. A null [targetDate] clears the target.
typedef GoalEdit = ({String title, String description, String priority, DateTime? targetDate, int? weeklyTargetMinutes});

/// What the add-link sheet and S08 collect. The server normalizes the URL and rejects anything but http(s).
typedef ResourceInput = ({String? title, String? url, ResourceType type, String? goalId, String? stepId});

LearningResource resourceFromApi(Map<String, dynamic> json) {
  final type = ResourceType.values.asNameMap()[json['type']] ?? ResourceType.website;
  final provider = json['provider'] as String?;
  final url = json['url'] as String?;
  return LearningResource(
    id: json['id'] as String,
    title: json['title'] as String,
    meta: provider == null ? type.label : '${type.label} · $provider',
    icon: type.icon,
    url: url == null ? null : Uri.tryParse(url),
  );
}

/// What the add/edit step sheet collects.
typedef StepInput = ({String title, String? description, int? estimatedMinutes});

/// Server-side roadmap item statuses the app sets.
enum StepProgress { todo, completed, skipped }

/// Marks the first step that isn't done or skipped as current; the rest stay upcoming (milestones keep their look).
List<RoadmapStep> normalizeSteps(List<RoadmapStep> steps) {
  var currentFound = false;
  return [
    for (final s in steps)
      switch (s.status) {
        StepStatus.completed || StepStatus.skipped => s,
        StepStatus.milestone when currentFound => s,
        _ when !currentFound => (() {
          currentFound = true;
          return s.copyWith(status: StepStatus.current);
        })(),
        _ => s.copyWith(status: StepStatus.upcoming),
      },
  ];
}

/// Recomputes the goal's step summary (progress, next step) from its steps.
GoalItem withSteps(GoalItem goal, List<RoadmapStep> steps, {String? roadmapId, String? roadmapTitle}) {
  final normalized = normalizeSteps(steps);
  final counted = normalized.where((s) => s.status != StepStatus.skipped).length;
  final current = normalized.where((s) => s.status == StepStatus.current).firstOrNull;
  return GoalItem(
    id: goal.id,
    title: goal.title,
    shortTitle: goal.shortTitle,
    description: goal.description,
    status: goal.status,
    priorityLabel: goal.priorityLabel,
    targetLabel: goal.targetLabel,
    roadmapTitle: roadmapTitle ?? goal.roadmapTitle,
    completedSteps: normalized.where((s) => s.status == StepStatus.completed).length,
    totalSteps: counted,
    nextStepTitle: current?.title ?? '',
    nextStepStage: current == null ? '' : 'Step ${current.number} of ${normalized.length}',
    sessionsThisWeek: goal.sessionsThisWeek,
    plannedThisWeek: goal.plannedThisWeek,
    adaptiveNote: goal.adaptiveNote,
    steps: normalized,
    resources: goal.resources,
    upcomingWork: goal.upcomingWork,
    queuedHint: goal.queuedHint,
    completedDateLabel: goal.completedDateLabel,
    roadmapId: roadmapId ?? goal.roadmapId,
    priority: goal.priority,
    targetDate: goal.targetDate,
    weeklyTargetMinutes: goal.weeklyTargetMinutes,
  );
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
    int? weeklyTargetMinutes,
  }) => _mutate(
    () => _repo.createGoal(
      title: title.trim(),
      priority: priority,
      category: category,
      targetDate: targetDate,
      weeklyTargetMinutes: weeklyTargetMinutes,
    ),
  );

  Future<void> setStatus(String goalId, GoalLifecycle status) => _mutate(() => _repo.setStatus(goalId, status));

  Future<void> deleteGoal(String goalId) => _mutate(() => _repo.deleteGoal(goalId));

  Future<void> updateGoal(String goalId, GoalEdit edit) => _mutate(() => _repo.updateGoal(goalId, edit));

  Future<void> toggleStepComplete(String goalId, String stepId) async {
    final goal = goalById(goalId);
    final step = stepById(goalId, stepId);
    if (goal?.roadmapId == null || step == null) return;
    final next = step.status == StepStatus.completed ? StepProgress.todo : StepProgress.completed;
    await _mutate(() => _repo.setStepProgress(goal!.roadmapId!, stepId, next));
  }

  Future<void> skipStep(String goalId, String stepId) =>
      _mutate(() => _repo.setStepProgress(goalById(goalId)!.roadmapId!, stepId, StepProgress.skipped));

  /// Adds a step, creating the goal's roadmap first when it has none.
  Future<void> addStep(String goalId, StepInput step) => _mutate(() async {
    final goal = goalById(goalId)!;
    final roadmapId = goal.roadmapId ?? await _repo.createRoadmap(goalId: goalId, title: goal.title);
    await _repo.addStep(roadmapId, step);
  });

  Future<void> updateStep(String goalId, String stepId, StepInput step) =>
      _mutate(() => _repo.updateStep(goalById(goalId)!.roadmapId!, stepId, step));

  Future<String> addResource(ResourceInput resource) => _mutate(() => _repo.addResource(resource));

  Future<void> deleteResource(String resourceId) => _mutate(() => _repo.deleteResource(resourceId));

  Future<void> deleteStep(String goalId, String stepId) =>
      _mutate(() => _repo.deleteStep(goalById(goalId)!.roadmapId!, stepId));

  /// S07: saves the roadmap described during onboarding, replacing the one saved earlier in onboarding (no steps yet).
  Future<String> saveOnboardingRoadmap({
    required String goalId,
    required String title,
    required String description,
    String? replacing,
    List<StepInput> steps = const [],
  }) => _mutate(() async {
    if (replacing != null) await _repo.deleteRoadmap(replacing);
    final id = await _repo.createRoadmap(goalId: goalId, title: title, description: description);
    for (final step in steps) {
      await _repo.addStep(id, step); // sequential: the server orders items by insertion
    }
    return id;
  });

  Future<void> toggleTask(String goalId, String stepId, String taskId) async {
    final step = stepById(goalId, stepId);
    final task = step?.tasks.where((t) => t.id == taskId).firstOrNull;
    if (task == null) return;
    await _mutate(() => _repo.toggleStepTask(taskId: taskId, completed: !task.completed));
    ref
      ..invalidate(taskDetailProvider(taskId))
      ..invalidate(tasksProvider);
  }

  Future<void> addTaskToStep(String goalId, String stepId, String title) async {
    final trimmed = title.trim();
    if (trimmed.isEmpty) return;
    await _mutate(() => _repo.createStepTask(goalId: goalId, stepId: stepId, title: trimmed));
    ref.invalidate(tasksProvider);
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
    priority: json['priority'] as String,
    targetDate: target == null ? null : DateTime.parse(target),
    weeklyTargetMinutes: (json['weekly_target_minutes'] as num?)?.toInt(),
  );
}

/// Roadmap items (flat, ordered per level) → steps in reading order: each item followed by its sub-items.
List<RoadmapStep> stepsFromApi(List<Map<String, dynamic>> items) {
  final children = <String?, List<Map<String, dynamic>>>{};
  for (final i in items) {
    children.putIfAbsent(i['parent_item_id'] as String?, () => []).add(i);
  }
  final ordered = <Map<String, dynamic>>[];
  void visit(String? parent) {
    final level = [...?children[parent]]..sort((a, b) => (a['position'] as int).compareTo(b['position'] as int));
    for (final i in level) {
      ordered.add(i);
      visit(i['id'] as String);
    }
  }

  visit(null);
  return [
    for (final (n, i) in ordered.indexed)
      RoadmapStep(
        id: i['id'] as String,
        number: n + 1,
        title: i['title'] as String,
        description: i['description'] as String? ?? '',
        status: switch (i['status'] as String) {
          'completed' => StepStatus.completed,
          'skipped' => StepStatus.skipped,
          _ => StepStatus.upcoming,
        },
        estimated: Duration(minutes: i['estimated_minutes'] as int? ?? 0),
        logged: Duration.zero,
      ),
  ];
}

class ApiGoalsRepository implements GoalsRepository {
  ApiGoalsRepository(this._api);

  final Dio _api;

  @override
  Future<List<GoalItem>> fetchGoals() => _guard(() async {
    final page = {'limit': 100};
    final (goals, roadmaps, resources, tasksRes) = await (
      _api.get<Map<String, dynamic>>('/goals', queryParameters: page),
      _api.get<Map<String, dynamic>>('/roadmaps', queryParameters: page),
      _api.get<Map<String, dynamic>>('/resources', queryParameters: page),
      _api.get<Map<String, dynamic>>('/tasks', queryParameters: page),
    ).wait;
    final links = (resources.data!['items'] as List).cast<Map<String, dynamic>>();
    List<LearningResource> linkedTo(String key, Set<String> ids) => [
      for (final r in links)
        if ((r[key] as List).any(ids.contains)) resourceFromApi(r),
    ];
    final tasksByStep = <String, List<Map<String, dynamic>>>{};
    for (final t in (tasksRes.data!['items'] as List).cast<Map<String, dynamic>>()) {
      final stepId = t['roadmap_item_id'] as String?;
      if (stepId != null) tasksByStep.putIfAbsent(stepId, () => []).add(t);
    }
    final roadmapByGoal = <String, Map<String, dynamic>>{};
    for (final r in (roadmaps.data!['items'] as List).cast<Map<String, dynamic>>()) {
      roadmapByGoal.putIfAbsent(r['goal_id'] as String, () => r); // oldest roadmap per goal
    }
    final itemsByRoadmap = <String, List<Map<String, dynamic>>>{};
    if (roadmapByGoal.isNotEmpty) {
      final allItemsRes = await _api.get<List<dynamic>>('/roadmaps/items');
      for (final raw in allItemsRes.data!.cast<Map<String, dynamic>>()) {
        final rId = raw['roadmap_id'] as String?;
        if (rId != null) itemsByRoadmap.putIfAbsent(rId, () => []).add(raw);
      }
    }
    return [
      for (final g in (goals.data!['items'] as List).cast<Map<String, dynamic>>())
        _withTasksAndResources(
          _withRoadmap(goalFromApi(g), roadmapByGoal[g['id']], itemsByRoadmap),
          linkedTo,
          tasksByStep,
        ),
    ];
  });

  /// Attaches step tasks, logged minutes, and linked resources to a goal and its steps.
  static GoalItem _withTasksAndResources(
    GoalItem goal,
    List<LearningResource> Function(String key, Set<String> ids) linkedTo,
    Map<String, List<Map<String, dynamic>>> tasksByStep,
  ) {
    final steps = [
      for (final s in goal.steps)
        (() {
          final stepTasks = tasksByStep[s.id] ?? const [];
          final mapped = [
            for (final t in stepTasks)
              StepTaskItem(
                id: t['id'] as String,
                title: t['title'] as String,
                subtitle: '${t['remaining_minutes'] ?? t['original_estimate_minutes'] ?? 45} min remaining',
                completed: t['status'] == 'completed',
                isCurrent: t['status'] == 'in_progress',
              ),
          ];
          final loggedMinutes = stepTasks.fold<int>(0, (sum, t) => sum + ((t['actual_minutes'] as int?) ?? 0));
          return s.copyWith(
            tasks: mapped,
            logged: Duration(minutes: loggedMinutes),
            resources: linkedTo('roadmap_item_ids', {s.id}),
          );
        })(),
    ];
    final seen = <String>{};
    return goal.copyWith(
      steps: steps,
      resources: [
        ...linkedTo('goal_ids', {goal.id}),
        ...linkedTo('roadmap_item_ids', {for (final s in steps) s.id}),
      ].where((r) => seen.add(r.id)).toList(),
    );
  }

  @override
  Future<String> addResource(ResourceInput r) => _guard(() async {
    final res = await _api.post<Map<String, dynamic>>(
      '/resources',
      data: {
        'title': ?r.title,
        'url': ?r.url,
        'type': r.type.name,
        'goal_ids': [?r.goalId],
        'roadmap_item_ids': [?r.stepId],
      },
    );
    return res.data!['id'] as String;
  });

  @override
  Future<void> deleteResource(String resourceId) => _guard(() => _api.delete<void>('/resources/$resourceId'));

  static GoalItem _withRoadmap(
    GoalItem goal,
    Map<String, dynamic>? roadmap,
    Map<String, List<Map<String, dynamic>>> itemsByRoadmap,
  ) {
    if (roadmap == null) return goal;
    final id = roadmap['id'] as String;
    // A roadmap saved from a description alone ("Add roadmap") has no items; it must not fail the whole list.
    final items = itemsByRoadmap[id] ?? const <Map<String, dynamic>>[];
    return withSteps(goal, stepsFromApi(items), roadmapId: id, roadmapTitle: roadmap['title'] as String);
  }

  @override
  Future<String> createRoadmap({required String goalId, required String title, String? description}) =>
      _guard(() async {
        final r = await _api.post<Map<String, dynamic>>(
          '/roadmaps',
          data: {'goal_id': goalId, 'title': title, 'description': ?description},
        );
        return r.data!['id'] as String;
      });

  @override
  Future<void> updateRoadmap({required String roadmapId, String? title, String? description}) => _guard(
    () => _api.patch<void>(
      '/roadmaps/$roadmapId',
      data: {'title': ?title, 'description': ?description},
    ),
  );

  @override
  Future<void> deleteRoadmap(String roadmapId) => _guard(() => _api.delete<void>('/roadmaps/$roadmapId'));

  @override
  Future<void> addStep(String roadmapId, StepInput step) =>
      _guard(() => _api.post<void>('/roadmaps/$roadmapId/items', data: _stepBody(step)));

  @override
  Future<void> updateStep(String roadmapId, String stepId, StepInput step) =>
      _guard(() => _api.patch<void>('/roadmaps/$roadmapId/items/$stepId', data: _stepBody(step)));

  @override
  Future<void> setStepProgress(String roadmapId, String stepId, StepProgress progress) =>
      _guard(() => _api.patch<void>('/roadmaps/$roadmapId/items/$stepId', data: {'status': progress.name}));

  @override
  Future<void> deleteStep(String roadmapId, String stepId) =>
      _guard(() => _api.delete<void>('/roadmaps/$roadmapId/items/$stepId'));

  @override
  Future<void> createStepTask({required String goalId, required String stepId, required String title}) => _guard(
    () => _api.post<void>('/tasks', data: {'title': title, 'goal_id': goalId, 'roadmap_item_id': stepId}),
  );

  @override
  Future<void> toggleStepTask({required String taskId, required bool completed, int actualMinutes = 0}) =>
      _guard(() async {
        if (completed) {
          await _api.post<void>('/tasks/$taskId/complete', data: {'actual_minutes': actualMinutes});
        } else {
          await _api.patch<void>('/tasks/$taskId', data: {'status': 'todo'});
        }
      });

  static Map<String, dynamic> _stepBody(StepInput step) => {
    'title': step.title,
    'description': step.description,
    'estimated_minutes': step.estimatedMinutes,
  };

  @override
  Future<String> createGoal({
    required String title,
    GoalPriority priority = GoalPriority.normal,
    LifeDomain? category,
    DateTime? targetDate,
    int? weeklyTargetMinutes,
  }) => _guard(() async {
    final r = await _api.post<Map<String, dynamic>>(
      '/goals',
      data: {
        'title': title,
        'priority': priority.name,
        'category': ?category?.name,
        'target_date': ?(targetDate == null ? null : DateFormat('yyyy-MM-dd').format(targetDate)),
        'weekly_target_minutes': ?weeklyTargetMinutes,
      },
    );
    return r.data!['id'] as String;
  });

  @override
  Future<void> setStatus(String goalId, GoalLifecycle status) =>
      _guard(() => _api.patch<void>('/goals/$goalId', data: {'status': status.name}));

  @override
  Future<void> updateGoal(String goalId, GoalEdit edit) => _guard(
    () => _api.patch<void>(
      '/goals/$goalId',
      data: {
        'title': edit.title.trim(),
        'description': edit.description.trim(),
        'priority': edit.priority,
        'target_date': edit.targetDate == null ? null : DateFormat('yyyy-MM-dd').format(edit.targetDate!),
        'weekly_target_minutes': edit.weeklyTargetMinutes,
      },
    ),
  );

  @override
  Future<List<GoalItem>> fetchArchivedGoals() => _guard(() async {
    final res = await _api.get<Map<String, dynamic>>('/goals', queryParameters: {'status': 'archived', 'limit': 100});
    return [for (final g in (res.data!['items'] as List).cast<Map<String, dynamic>>()) goalFromApi(g)];
  });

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
