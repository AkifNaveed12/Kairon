import 'dart:math';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/networking/api_client.dart';
import '../../../core/sync/sync_controller.dart';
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
    String priority = 'normal',
    DateTime? deadline,
  });
  Future<void> setCompleted(String taskId, {required bool completed, int actualMinutes = 0});
  Future<TaskChecklistItem> addChecklistItem(String taskId, String title);
  Future<void> toggleChecklistItem(String taskId, String itemId, {required bool completed});
  Future<void> saveNote(String taskId, String note);
}

final taskRepositoryProvider = Provider<TaskRepository>(
  (ref) => ApiTaskRepository(ref.watch(apiClientProvider), ref.read(syncControllerProvider.notifier)),
);

final tasksProvider = AsyncNotifierProvider<TasksNotifier, Map<String, TaskDetail>>(TasksNotifier.new);

final taskDetailProvider = FutureProvider.autoDispose.family<TaskDetail?, String>((ref, taskId) {
  ref.watch(syncControllerProvider.select((s) => s.syncRevision));
  return ref.watch(taskRepositoryProvider).fetchTask(taskId);
});

class TasksNotifier extends AsyncNotifier<Map<String, TaskDetail>> {
  TaskRepository get _repo => ref.read(taskRepositoryProvider);

  @override
  Future<Map<String, TaskDetail>> build() async {
    ref.watch(syncControllerProvider.select((s) => s.syncRevision));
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
  ApiTaskRepository(this._api, [this._sync]);

  final Dio _api;
  final SyncController? _sync;

  static const _snapshotKey = 'tasks_snapshot';
  static final _rand = Random.secure();

  static String _idempotencyKey() =>
      'tsk-${DateTime.now().microsecondsSinceEpoch}-${_rand.nextInt(1 << 20).toRadixString(16)}';

  @override
  Future<List<TaskDetail>> fetchTasks({String? goalId, String? roadmapItemId}) async {
    final isFullSnapshot = goalId == null && roadmapItemId == null;
    final cached = isFullSnapshot ? await _sync?.readCache(_snapshotKey) : null;
    final cursor = cached?.serverSyncedAt;
    try {
      final res = await _api.get<Map<String, dynamic>>(
        '/tasks',
        queryParameters: {
          'limit': 100,
          'goal_id': ?goalId,
          'roadmap_item_id': ?roadmapItemId,
          if (cursor != null) 'updated_since': cursor.toUtc().toIso8601String(),
        },
      );
      final incoming = (res.data!['items'] as List).cast<Map<String, dynamic>>();
      final syncedAt = res.data!['synced_at'] != null
          ? DateTime.parse(res.data!['synced_at'] as String).toUtc()
          : DateTime.now().toUtc();

      final List<Map<String, dynamic>> merged;
      if (isFullSnapshot && cursor != null && cached != null) {
        final byId = {
          for (final item in (cached.payload['items'] as List? ?? const []).cast<Map<String, dynamic>>())
            item['id'] as String: item,
        };
        for (final row in incoming) {
          final id = row['id'] as String;
          if ((row['status'] as String?) == 'archived') {
            byId.remove(id);
          } else {
            byId[id] = row;
          }
        }
        merged = byId.values.toList();
      } else {
        merged = incoming;
      }

      if (isFullSnapshot) {
        await _sync?.writeCache(_snapshotKey, {'items': merged}, serverSyncedAt: syncedAt);
      } else {
        _sync?.recordOnlineSuccess(serverSyncedAt: syncedAt);
      }
      return [for (final t in merged) taskFromApi(t)];
    } on DioException catch (e) {
      if (isNetworkDioError(e) && cached != null) {
        _sync?.recordNetworkFailure();
        final cachedItems = (cached.payload['items'] as List? ?? const []).cast<Map<String, dynamic>>();
        return [for (final t in cachedItems) taskFromApi(t)];
      }
      if (isNetworkDioError(e)) _sync?.recordNetworkFailure();
      throw ApiException.fromDio(e);
    }
  }

  @override
  Future<TaskDetail?> fetchTask(String taskId) async {
    try {
      final responses = await Future.wait<Response<dynamic>>([
        _api.get<Map<String, dynamic>>('/tasks/$taskId'),
        _api.get<List<dynamic>>('/tasks/$taskId/checklist'),
      ]);
      final taskData = responses[0].data! as Map<String, dynamic>;
      final checklistRaw = (responses[1].data! as List<dynamic>).cast<Map<String, dynamic>>();
      await _sync?.writeCache('task:$taskId', {'task': taskData, 'checklist': checklistRaw});
      final checklist = [for (final item in checklistRaw) checklistItemFromApi(item)];
      return taskFromApi(taskData, checklist: checklist);
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) return null;
      if (isNetworkDioError(e)) {
        _sync?.recordNetworkFailure();
        final cachedDetail = await _sync?.readCache('task:$taskId');
        if (cachedDetail != null) {
          final checklistRaw = (cachedDetail.payload['checklist'] as List? ?? const []).cast<Map<String, dynamic>>();
          return taskFromApi(
            Map<String, dynamic>.from(cachedDetail.payload['task'] as Map),
            checklist: [for (final item in checklistRaw) checklistItemFromApi(item)],
          );
        }
        final cachedSnap = await _sync?.readCache(_snapshotKey);
        if (cachedSnap != null) {
          for (final row in (cachedSnap.payload['items'] as List? ?? const []).cast<Map<String, dynamic>>()) {
            if (row['id'] == taskId) return taskFromApi(row);
          }
        }
      }
      throw ApiException.fromDio(e);
    }
  }

  @override
  Future<TaskDetail> createTask({
    required String title,
    String? goalId,
    String? roadmapItemId,
    int estimateMinutes = 45,
    String? description,
    String priority = 'normal',
    DateTime? deadline,
  }) => _guard(() async {
    final res = await _api.post<Map<String, dynamic>>(
      '/tasks',
      options: Options(headers: {'Idempotency-Key': _idempotencyKey()}),
      data: {
        'title': title,
        'goal_id': ?goalId,
        'roadmap_item_id': ?roadmapItemId,
        'original_estimate_minutes': estimateMinutes,
        'description': ?description,
        'priority': priority,
        'deadline': ?deadline?.toUtc().toIso8601String(),
      },
    );
    return taskFromApi(res.data!);
  });

  @override
  Future<void> setCompleted(String taskId, {required bool completed, int actualMinutes = 0}) async {
    final key = _idempotencyKey();
    final method = completed ? 'POST' : 'PATCH';
    final path = completed ? '/tasks/$taskId/complete' : '/tasks/$taskId';
    final body = completed ? {'actual_minutes': actualMinutes} : {'status': 'todo'};
    try {
      await _api.request<void>(
        path,
        options: Options(method: method, headers: {'Idempotency-Key': key}),
        data: body,
      );
      _sync?.recordOnlineSuccess();
    } on DioException catch (e) {
      if (isNetworkDioError(e) && _sync != null) {
        final cachedTask = await _cachedTaskJson(taskId);
        await _sync.enqueue(
          operation: completed ? 'task.complete' : 'task.reopen',
          method: method,
          path: path,
          body: body,
          entityVersion: cachedTask?['version'] as int?,
        );
        await _patchCachedTask(taskId, (t) {
          t['status'] = completed ? 'completed' : 'todo';
          if (completed) {
            t['remaining_minutes'] = 0;
            t['actual_minutes'] = ((t['actual_minutes'] as int?) ?? 0) + actualMinutes;
          }
        });
        return;
      }
      throw ApiException.fromDio(e);
    }
  }

  @override
  Future<TaskChecklistItem> addChecklistItem(String taskId, String title) async {
    final key = _idempotencyKey();
    final body = {'title': title, 'subtitle': 'Added during prep'};
    try {
      final res = await _api.post<Map<String, dynamic>>(
        '/tasks/$taskId/checklist',
        options: Options(headers: {'Idempotency-Key': key}),
        data: body,
      );
      _sync?.recordOnlineSuccess();
      return checklistItemFromApi(res.data!);
    } on DioException catch (e) {
      if (isNetworkDioError(e) && _sync != null) {
        await _sync.enqueue(
          operation: 'checklist.add',
          method: 'POST',
          path: '/tasks/$taskId/checklist',
          body: body,
        );
        final tempId = 'tmp-${DateTime.now().microsecondsSinceEpoch}';
        final raw = {'id': tempId, 'title': title, 'subtitle': 'Queued offline', 'completed': false, 'position': 999};
        await _patchCachedChecklist(taskId, (list) => list.add(raw));
        return checklistItemFromApi(raw);
      }
      throw ApiException.fromDio(e);
    }
  }

  @override
  Future<void> toggleChecklistItem(String taskId, String itemId, {required bool completed}) async {
    if (itemId.startsWith('tmp-')) {
      await _patchCachedChecklist(taskId, (list) {
        for (final item in list) {
          if (item['id'] == itemId) item['completed'] = completed;
        }
      });
      return;
    }
    final key = _idempotencyKey();
    final body = {'completed': completed};
    try {
      await _api.patch<void>(
        '/tasks/$taskId/checklist/$itemId',
        options: Options(headers: {'Idempotency-Key': key}),
        data: body,
      );
      _sync?.recordOnlineSuccess();
    } on DioException catch (e) {
      if (isNetworkDioError(e) && _sync != null) {
        await _sync.enqueue(
          operation: 'checklist.toggle',
          method: 'PATCH',
          path: '/tasks/$taskId/checklist/$itemId',
          body: body,
        );
        await _patchCachedChecklist(taskId, (list) {
          for (final item in list) {
            if (item['id'] == itemId) item['completed'] = completed;
          }
        });
        return;
      }
      throw ApiException.fromDio(e);
    }
  }

  @override
  Future<void> saveNote(String taskId, String note) async {
    final key = _idempotencyKey();
    final cachedTask = await _cachedTaskJson(taskId);
    final version = cachedTask?['version'] as int?;
    final body = {'note': note, 'version': ?version};
    try {
      await _api.patch<void>(
        '/tasks/$taskId',
        options: Options(headers: {'Idempotency-Key': key, if (version != null) 'If-Match': '"$version"'}),
        data: body,
      );
      _sync?.recordOnlineSuccess();
    } on DioException catch (e) {
      if (isNetworkDioError(e) && _sync != null) {
        await _sync.enqueue(
          operation: 'task.note',
          method: 'PATCH',
          path: '/tasks/$taskId',
          body: body,
          entityVersion: version,
        );
        await _patchCachedTask(taskId, (t) => t['note'] = note);
        return;
      }
      throw ApiException.fromDio(e);
    }
  }

  Future<Map<String, dynamic>?> _cachedTaskJson(String taskId) async {
    final detail = await _sync?.readCache('task:$taskId');
    if (detail != null) return Map<String, dynamic>.from(detail.payload['task'] as Map);
    final snap = await _sync?.readCache(_snapshotKey);
    if (snap != null) {
      for (final row in (snap.payload['items'] as List? ?? const []).cast<Map<String, dynamic>>()) {
        if (row['id'] == taskId) return row;
      }
    }
    return null;
  }

  Future<void> _patchCachedTask(String taskId, void Function(Map<String, dynamic> task) update) async {
    final sync = _sync;
    if (sync == null) return;
    final detail = await sync.readCache('task:$taskId');
    if (detail != null) {
      final task = Map<String, dynamic>.from(detail.payload['task'] as Map);
      update(task);
      await sync.writeCache(
        'task:$taskId',
        {...detail.payload, 'task': task},
        serverSyncedAt: detail.serverSyncedAt,
        markOnline: false,
      );
    }
    final snap = await sync.readCache(_snapshotKey);
    if (snap != null) {
      final items = [
        for (final row in (snap.payload['items'] as List? ?? const []).cast<Map<String, dynamic>>())
          if (row['id'] == taskId) (() {
            final copy = Map<String, dynamic>.from(row);
            update(copy);
            return copy;
          })() else row,
      ];
      await sync.writeCache(_snapshotKey, {'items': items}, serverSyncedAt: snap.serverSyncedAt, markOnline: false);
    }
  }

  Future<void> _patchCachedChecklist(String taskId, void Function(List<Map<String, dynamic>> items) update) async {
    final sync = _sync;
    if (sync == null) return;
    final detail = await sync.readCache('task:$taskId');
    if (detail == null) return;
    final checklist = [
      for (final item in (detail.payload['checklist'] as List? ?? const []).cast<Map<String, dynamic>>())
        Map<String, dynamic>.from(item),
    ];
    update(checklist);
    await sync.writeCache(
      'task:$taskId',
      {...detail.payload, 'checklist': checklist},
      serverSyncedAt: detail.serverSyncedAt,
      markOnline: false,
    );
  }

  Future<T> _guard<T>(Future<T> Function() request) async {
    try {
      return await request();
    } on DioException catch (e) {
      if (isNetworkDioError(e)) _sync?.recordNetworkFailure();
      throw ApiException.fromDio(e);
    }
  }
}
