import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/networking/api_client.dart';
import '../../goals/domain/goal_models.dart';
import '../domain/task_models.dart';

abstract interface class TaskRepository {
  Future<List<TaskDetail>> fetchTasks({String? goalId, String? roadmapItemId});
  Future<TaskDetail?> fetchTask(String taskId);
  Future<TaskDetail> createTask({
    required String title,
    String? goalId,
    String? roadmapItemId,
    int estimateMinutes = 45,
    String? description,
  });
  Future<void> setCompleted(String taskId, {required bool completed, int actualMinutes = 0});
  Future<TaskChecklistItem> addChecklistItem(String taskId, String title);
  Future<void> toggleChecklistItem(String taskId, String itemId, {required bool completed});
  Future<void> saveNote(String taskId, String note);
}

final taskRepositoryProvider = Provider<TaskRepository>((ref) => ApiTaskRepository(ref.watch(apiClientProvider)));

final tasksProvider = AsyncNotifierProvider<TasksNotifier, Map<String, TaskDetail>>(TasksNotifier.new);

final taskDetailProvider = FutureProvider.autoDispose.family<TaskDetail?, String>(
  (ref, taskId) => ref.watch(taskRepositoryProvider).fetchTask(taskId),
);

class TasksNotifier extends AsyncNotifier<Map<String, TaskDetail>> {
  TaskRepository get _repo => ref.read(taskRepositoryProvider);

  @override
  Future<Map<String, TaskDetail>> build() async {
    final items = await ref.watch(taskRepositoryProvider).fetchTasks();
    return {for (final t in items) t.id: t};
  }

  Future<void> toggleChecklistItem(String taskId, String itemId, {required bool completed}) async {
    await _repo.toggleChecklistItem(taskId, itemId, completed: completed);
    ref.invalidate(taskDetailProvider(taskId));
    ref.invalidateSelf();
  }

  Future<void> addChecklistItem(String taskId, String title) async {
    final trimmed = title.trim();
    if (trimmed.isEmpty) return;
    await _repo.addChecklistItem(taskId, trimmed);
    ref.invalidate(taskDetailProvider(taskId));
    ref.invalidateSelf();
  }

  Future<void> saveNote(String taskId, String note) async {
    final trimmed = note.trim();
    if (trimmed.isEmpty) return;
    await _repo.saveNote(taskId, trimmed);
    ref.invalidate(taskDetailProvider(taskId));
    ref.invalidateSelf();
  }
}

String taskStatusLabel(String status) => switch (status) {
  'in_progress' => 'In progress',
  'paused' => 'Paused',
  'completed' => 'Completed',
  'skipped' => 'Skipped',
  'cancelled' => 'Cancelled',
  'archived' => 'Archived',
  _ => 'Todo',
};

TaskDetail taskFromApi(
  Map<String, dynamic> json, {
  List<TaskChecklistItem> checklist = const [],
  List<LearningResource> resources = const [],
  String? dependsOn,
}) {
  final status = json['status'] as String? ?? 'todo';
  final original = json['original_estimate_minutes'] as int? ?? 45;
  final remaining = json['remaining_minutes'] as int? ?? original;
  final actual = json['actual_minutes'] as int? ?? 0;
  final plannedMinutes = remaining > 0 ? remaining : original;
  final priority = (json['priority'] as String? ?? 'normal').toUpperCase();
  final description = json['description'] as String?;

  // Mark the first unfinished checklist item as "Next up" for S17/S18 visual hierarchy.
  var nextAssigned = false;
  final normalizedChecklist = [
    for (final item in checklist)
      if (!item.completed && !nextAssigned)
        (() {
          nextAssigned = true;
          return item.copyWith(isNext: true);
        })()
      else
        item.copyWith(isNext: false),
  ];

  return TaskDetail(
    id: json['id'] as String,
    goalId: json['goal_id'] as String?,
    roadmapItemId: json['roadmap_item_id'] as String?,
    status: status,
    originalEstimateMinutes: original,
    remainingMinutes: remaining,
    actualMinutes: actual,
    version: json['version'] as int? ?? 1,
    eyebrow: 'TASK · $priority PRIORITY',
    breadcrumb: 'Goals',
    statusLabel: taskStatusLabel(status),
    title: json['title'] as String,
    sessionTimeLabel: status == 'completed' ? 'Completed · $actual min logged' : 'Flexible · $plannedMinutes min session',
    plannedDuration: Duration(minutes: plannedMinutes),
    sessionSubtitle: '${actual}m logged · ${remaining}m remaining of ${original}m estimate',
    syncReason: '$plannedMinutes minutes planned for your next focus block.',
    scope: (description == null || description.trim().isEmpty) ? 'No scope notes added yet.' : description,
    checklist: normalizedChecklist,
    resources: resources,
    note: json['note'] as String?,
    dependsOn: dependsOn,
  );
}

TaskChecklistItem checklistItemFromApi(Map<String, dynamic> json) => TaskChecklistItem(
  id: json['id'] as String,
  title: json['title'] as String,
  subtitle: json['subtitle'] as String? ?? ((json['completed'] as bool? ?? false) ? 'Completed' : 'Ready'),
  completed: json['completed'] as bool? ?? false,
  position: json['position'] as int? ?? 0,
);

class ApiTaskRepository implements TaskRepository {
  ApiTaskRepository(this._api);

  final Dio _api;

  @override
  Future<List<TaskDetail>> fetchTasks({String? goalId, String? roadmapItemId}) => _guard(() async {
    final res = await _api.get<Map<String, dynamic>>(
      '/tasks',
      queryParameters: {'limit': 100, 'goal_id': ?goalId, 'roadmap_item_id': ?roadmapItemId},
    );
    return [for (final t in (res.data!['items'] as List).cast<Map<String, dynamic>>()) taskFromApi(t)];
  });

  @override
  Future<TaskDetail?> fetchTask(String taskId) => _guard(() async {
    try {
      final (taskRes, checklistRes) = await (
        _api.get<Map<String, dynamic>>('/tasks/$taskId'),
        _api.get<List<dynamic>>('/tasks/$taskId/checklist'),
      ).wait;
      final checklist = [
        for (final item in checklistRes.data!.cast<Map<String, dynamic>>()) checklistItemFromApi(item),
      ];
      return taskFromApi(taskRes.data!, checklist: checklist);
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) return null;
      rethrow;
    }
  });

  @override
  Future<TaskDetail> createTask({
    required String title,
    String? goalId,
    String? roadmapItemId,
    int estimateMinutes = 45,
    String? description,
  }) => _guard(() async {
    final res = await _api.post<Map<String, dynamic>>(
      '/tasks',
      data: {
        'title': title,
        'goal_id': ?goalId,
        'roadmap_item_id': ?roadmapItemId,
        'original_estimate_minutes': estimateMinutes,
        'description': ?description,
      },
    );
    return taskFromApi(res.data!);
  });

  @override
  Future<void> setCompleted(String taskId, {required bool completed, int actualMinutes = 0}) => _guard(() async {
    if (completed) {
      await _api.post<void>('/tasks/$taskId/complete', data: {'actual_minutes': actualMinutes});
    } else {
      await _api.patch<void>('/tasks/$taskId', data: {'status': 'todo'});
    }
  });

  @override
  Future<TaskChecklistItem> addChecklistItem(String taskId, String title) => _guard(() async {
    final res = await _api.post<Map<String, dynamic>>(
      '/tasks/$taskId/checklist',
      data: {'title': title, 'subtitle': 'Added during prep'},
    );
    return checklistItemFromApi(res.data!);
  });

  @override
  Future<void> toggleChecklistItem(String taskId, String itemId, {required bool completed}) =>
      _guard(() => _api.patch<void>('/tasks/$taskId/checklist/$itemId', data: {'completed': completed}));

  @override
  Future<void> saveNote(String taskId, String note) =>
      _guard(() => _api.patch<void>('/tasks/$taskId', data: {'note': note}));

  Future<T> _guard<T>(Future<T> Function() request) async {
    try {
      return await request();
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }
}
