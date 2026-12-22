import 'package:kairon/features/focus_session/data/focus_repository.dart';
import 'package:kairon/features/focus_session/domain/focus_models.dart';
import 'package:kairon/features/goals/domain/goal_models.dart';
import 'package:kairon/features/tasks/data/task_repository.dart';
import 'package:kairon/features/tasks/domain/task_models.dart';
import 'package:material_symbols_icons/symbols.dart';

/// In-memory task + focus session fixtures for widget tests (the app uses the API).
class FixtureTaskRepository implements TaskRepository {
  ({String title, String? goalId, int minutes, String priority, DateTime? deadline})? lastCreate;

  FixtureTaskRepository() : _tasks = _seed();

  final Map<String, TaskDetail> _tasks;
  int _seq = 1;

  @override
  Future<List<TaskDetail>> fetchTasks({String? goalId, String? roadmapItemId}) async => [
    for (final t in _tasks.values)
      if ((goalId == null || t.goalId == goalId) && (roadmapItemId == null || t.roadmapItemId == roadmapItemId)) t,
  ];

  @override
  Future<TaskDetail?> fetchTask(String taskId) async => _tasks[taskId] ?? _tasks.values.first;

  @override
  Future<TaskDetail> createTask({
    required String title,
    String? goalId,
    String? roadmapItemId,
    int estimateMinutes = 45,
    String? description,
    String priority = 'normal',
    DateTime? deadline,
  }) async {
    lastCreate = (title: title, goalId: goalId, minutes: estimateMinutes, priority: priority, deadline: deadline);
    final id = 'task-new-${_seq++}';
    final created = TaskDetail(
      id: id,
      goalId: goalId,
      roadmapItemId: roadmapItemId,
      originalEstimateMinutes: estimateMinutes,
      remainingMinutes: estimateMinutes,
      eyebrow: 'TASK · NORMAL PRIORITY',
      breadcrumb: 'Goals',
      statusLabel: 'Todo',
      title: title,
      sessionTimeLabel: 'Flexible · $estimateMinutes min session',
      plannedDuration: Duration(minutes: estimateMinutes),
      sessionSubtitle: '0m logged · ${estimateMinutes}m remaining of ${estimateMinutes}m estimate',
      syncReason: '$estimateMinutes minutes planned.',
      scope: description ?? 'No scope notes added yet.',
      checklist: const [],
      resources: const [],
    );
    _tasks[id] = created;
    return created;
  }

  @override
  Future<void> setCompleted(String taskId, {required bool completed, int actualMinutes = 0}) async {
    final task = _tasks[taskId];
    if (task == null) return;
    _tasks[taskId] = task.copyWith(
      status: completed ? 'completed' : 'todo',
      statusLabel: completed ? 'Completed' : 'Todo',
      remainingMinutes: completed ? 0 : task.originalEstimateMinutes,
      actualMinutes: task.actualMinutes + actualMinutes,
    );
  }

  @override
  Future<TaskChecklistItem> addChecklistItem(String taskId, String title) async {
    final task = _tasks[taskId] ?? _tasks.values.first;
    final item = TaskChecklistItem(
      id: 'chk-${_seq++}',
      title: title,
      subtitle: 'Added during prep',
      position: task.checklist.length,
    );
    _tasks[task.id] = task.copyWith(checklist: [...task.checklist, item]);
    return item;
  }

  @override
  Future<void> toggleChecklistItem(String taskId, String itemId, {required bool completed}) async {
    final task = _tasks[taskId] ?? _tasks.values.first;
    _tasks[task.id] = task.copyWith(
      checklist: [for (final item in task.checklist) item.id == itemId ? item.copyWith(completed: completed) : item],
    );
  }

  @override
  Future<void> saveNote(String taskId, String note) async {
    final task = _tasks[taskId] ?? _tasks.values.first;
    _tasks[task.id] = task.copyWith(note: note);
  }

  static Map<String, TaskDetail> _seed() {
    const resources = [
      LearningResource(
        id: 'res-docs',
        title: 'Python Official Docs: Data Structures',
        meta: 'Documentation · Section 5.1 Trees & Lists',
        icon: Symbols.menu_book,
      ),
      LearningResource(
        id: 'res-lc-450',
        title: 'LeetCode: Delete Node in a BST #450',
        meta: 'Interactive Problem Set · 4 of 8 solved',
        icon: Symbols.code,
      ),
    ];

    const primary = TaskDetail(
      id: 'task-bst-delete',
      eyebrow: 'GOAL: PYTHON & ML · STEP 02 · BST IMPLEMENTATION',
      breadcrumb: 'Goals',
      statusLabel: 'Scheduled',
      title: 'Delete node operation & edge cases',
      sessionTimeLabel: 'Today · 17:00 – 17:45',
      plannedDuration: Duration(minutes: 45),
      sessionSubtitle: 'Not started · Planned around your commute buffer and evening review',
      syncReason:
          '45 minutes reserved. Completing this advances BST Implementation to 66% and prepares tree balance checks for tomorrow.',
      scope:
          'Implement deletion cases for BST nodes: leaf node (no children), single child node, and two children (in-order successor replacement). Handle root node deletion and null edge cases.',
      checklist: [
        TaskChecklistItem(
          id: 'chk-1',
          title: 'Leaf node removal logic',
          subtitle: 'Completed · 10 min',
          completed: true,
        ),
        TaskChecklistItem(
          id: 'chk-2',
          title: 'Single-child node splice & pointer rewire',
          subtitle: 'Parent pointer rerouting',
          isNext: true,
        ),
        TaskChecklistItem(
          id: 'chk-3',
          title: 'Two-child node in-order successor swap',
          subtitle: 'Right-subtree minimum replacement',
        ),
        TaskChecklistItem(
          id: 'chk-4',
          title: 'Unit test empty tree, single-node tree, and root deletion',
          subtitle: 'Boundary & null references',
        ),
      ],
      resources: resources,
      note:
          'Remember to verify memory deallocation behavior and handle parent pointer updates when replacing in-order successor.',
      dependsOn: 'Recursive insertion & search algorithms',
      nextTask: 'Tree height and balance factor check (Scheduled Tomorrow · 14:30)',
    );

    final linearAlgebra = TaskDetail(
      id: 'task-linear-algebra',
      eyebrow: 'GOAL: SEMESTER EXAMS · STAGE 3 · VECTORS & MATRICES',
      breadcrumb: 'Plan',
      statusLabel: 'Scheduled',
      title: 'ML Basics: Linear Algebra Refresh',
      sessionTimeLabel: 'Today · 20:30 – 21:15',
      plannedDuration: const Duration(minutes: 45),
      sessionSubtitle: 'Scheduled evening block · Preserves your commute & gym buffer',
      syncReason: '45 minutes reserved after recovery so you finish Stage 3 review on schedule.',
      scope: 'Review dot products, matrix multiplication dimensions, and eigenvalue intuition with 4 worked drills.',
      checklist: const [
        TaskChecklistItem(
          id: 'la-1',
          title: 'Review vector dot & cross product identities',
          subtitle: '10 min warmup',
          isNext: true,
        ),
        TaskChecklistItem(id: 'la-2', title: 'Solve 4 matrix transformation exercises', subtitle: '25 min practice'),
        TaskChecklistItem(id: 'la-3', title: 'Summarize key formulas for flashcards', subtitle: '10 min wrap-up'),
      ],
      resources: [resources[0]],
      note: 'Focus on geometric intuition for projections before memorizing formulas.',
      dependsOn: 'Matrix rank & inverse foundations',
      nextTask: 'Eigenvalues & PCA intuition (Thursday · 20:00)',
    );

    return {primary.id: primary, linearAlgebra.id: linearAlgebra};
  }
}

class FixtureFocusRepository implements FocusRepository {
  FixtureFocusRepository([this.tasks]);

  final FixtureTaskRepository? tasks;
  final Map<String, FocusSessionRecord> sessions = {};
  int _seq = 1;

  @override
  Future<FocusSessionRecord> startSession({required String taskId, int? plannedMinutes, String? note}) async {
    final task = await tasks?.fetchTask(taskId);
    final id = 'sess-${_seq++}';
    final session = FocusSessionRecord(
      id: id,
      taskId: taskId,
      status: 'active',
      startedAt: DateTime.now(),
      plannedMinutes: plannedMinutes ?? task?.plannedDuration.inMinutes ?? 45,
      note: note ?? task?.note,
    );
    sessions[id] = session;
    return session;
  }

  @override
  Future<FocusSessionRecord?> getSession(String sessionId) async => sessions[sessionId];

  @override
  Future<FocusSessionRecord> pauseSession(String sessionId) async =>
      sessions[sessionId] = sessions[sessionId]!.copyWith(status: 'paused', pausedAt: DateTime.now());

  @override
  Future<FocusSessionRecord> resumeSession(String sessionId) async =>
      sessions[sessionId] = sessions[sessionId]!.copyWith(status: 'active');

  @override
  Future<FocusFinishResult> finishSession(String sessionId, {int? actualMinutes, String? note}) async {
    final existing = sessions[sessionId]!;
    if (existing.isFinished) {
      return FocusFinishResult(
        session: existing,
        actualMinutes: existing.actualMinutes ?? 0,
        plannedMinutes: existing.plannedMinutes,
        remainingMinutes: 0,
      );
    }
    final minutes = actualMinutes ?? 25;
    final finished = existing.copyWith(
      status: 'finished',
      finishedAt: DateTime.now(),
      actualMinutes: minutes,
      note: note ?? existing.note,
    );
    sessions[sessionId] = finished;
    if (finished.taskId != null && tasks != null && note != null) {
      await tasks!.saveNote(finished.taskId!, note);
    }
    return FocusFinishResult(
      session: finished,
      actualMinutes: minutes,
      plannedMinutes: finished.plannedMinutes,
      remainingMinutes: (finished.plannedMinutes - minutes).clamp(0, 10000),
    );
  }

  @override
  Future<FocusSessionRecord> updateNote(String sessionId, String note) async {
    final updated = sessions[sessionId] = sessions[sessionId]!.copyWith(note: note);
    if (updated.taskId != null && tasks != null) {
      await tasks!.saveNote(updated.taskId!, note);
    }
    return updated;
  }
}
