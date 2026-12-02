import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../goals/domain/goal_models.dart';
import '../domain/task_models.dart';

abstract interface class TaskRepository {
  Map<String, TaskDetail> initialTasks();
}

// shortcut: dev fixture until FastAPI tasks endpoints exist (PLANNING.md Phase 8).
final taskRepositoryProvider = Provider<TaskRepository>((_) => FixtureTaskRepository());

final tasksProvider = NotifierProvider<TasksNotifier, Map<String, TaskDetail>>(TasksNotifier.new);

class TasksNotifier extends Notifier<Map<String, TaskDetail>> {
  @override
  Map<String, TaskDetail> build() => ref.watch(taskRepositoryProvider).initialTasks();

  TaskDetail taskOrDefault(String id) => state[id] ?? state.values.first;

  void toggleChecklistItem(String taskId, String itemId) {
    final task = taskOrDefault(taskId);
    final updated = [
      for (final item in task.checklist) item.id == itemId ? item.copyWith(completed: !item.completed) : item,
    ];
    state = {...state, task.id: task.copyWith(checklist: updated)};
  }

  void addChecklistItem(String taskId, String title) {
    final trimmed = title.trim();
    if (trimmed.isEmpty) return;
    final task = taskOrDefault(taskId);
    final updated = [
      ...task.checklist,
      TaskChecklistItem(
        id: 'chk-${DateTime.now().millisecondsSinceEpoch}',
        title: trimmed,
        subtitle: 'Added during prep',
      ),
    ];
    state = {...state, task.id: task.copyWith(checklist: updated)};
  }

  void saveNote(String taskId, String note) {
    final trimmed = note.trim();
    if (trimmed.isEmpty) return;
    final task = taskOrDefault(taskId);
    state = {...state, task.id: task.copyWith(note: trimmed)};
  }
}

class FixtureTaskRepository implements TaskRepository {
  @override
  Map<String, TaskDetail> initialTasks() {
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
      note: 'Remember to verify memory deallocation behavior and handle parent pointer updates when replacing in-order successor.',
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
        TaskChecklistItem(id: 'la-1', title: 'Review vector dot & cross product identities', subtitle: '10 min warmup', isNext: true),
        TaskChecklistItem(id: 'la-2', title: 'Solve 4 matrix transformation exercises', subtitle: '25 min practice'),
        TaskChecklistItem(id: 'la-3', title: 'Summarize key formulas for flashcards', subtitle: '10 min wrap-up'),
      ],
      resources: [resources[0]],
      note: 'Focus on geometric intuition for projections before memorizing formulas.',
      dependsOn: 'Matrix rank & inverse foundations',
      nextTask: 'Eigenvalues & PCA intuition (Thursday · 20:00)',
    );

    return {
      primary.id: primary,
      linearAlgebra.id: linearAlgebra,
    };
  }
}
