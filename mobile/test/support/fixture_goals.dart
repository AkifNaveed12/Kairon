import 'package:kairon/features/goals/data/goals_repository.dart';
import 'package:kairon/features/goals/domain/goal_models.dart';
import 'package:kairon/features/onboarding/domain/onboarding_models.dart';
import 'package:material_symbols_icons/symbols.dart';

/// In-memory goals with rich sample steps/resources for widget tests (the app uses the API).
class FixtureGoalsRepository implements GoalsRepository {
  late final List<GoalItem> _goals = _seed();

  @override
  Future<List<GoalItem>> fetchGoals() async => [
    for (final g in _goals)
      g.roadmapId == null && g.steps.isNotEmpty ? withSteps(g, g.steps, roadmapId: 'rm-${g.id}') : g,
  ];

  @override
  Future<String> createGoal({
    required String title,
    GoalPriority priority = GoalPriority.normal,
    LifeDomain? category,
    DateTime? targetDate,
    int? weeklyTargetMinutes,
  }) async {
    final id = 'goal-${_goals.length + 1}';
    _goals.insert(
      0,
      GoalItem(
        id: id,
        title: title,
        shortTitle: title,
        description: '',
        status: GoalStatus.active,
        priorityLabel: priority.label,
        targetLabel: 'No target date',
        roadmapTitle: title,
        completedSteps: 0,
        totalSteps: 0,
        nextStepTitle: '',
        nextStepStage: '',
        sessionsThisWeek: 0,
        plannedThisWeek: Duration.zero,
      ),
    );
    return id;
  }

  final List<GoalItem> _archived = [];

  @override
  Future<List<GoalItem>> fetchArchivedGoals() async => List.of(_archived);

  @override
  Future<void> updateGoal(String goalId, GoalEdit edit) async {
    final i = _goals.indexWhere((g) => g.id == goalId);
    final g = _goals[i];
    _goals[i] = GoalItem(
      id: g.id,
      title: edit.title,
      shortTitle: edit.title,
      description: edit.description,
      status: g.status,
      priorityLabel: GoalPriority.values.byName(edit.priority).label,
      targetLabel: g.targetLabel,
      roadmapTitle: g.roadmapTitle,
      completedSteps: g.completedSteps,
      totalSteps: g.totalSteps,
      nextStepTitle: g.nextStepTitle,
      nextStepStage: g.nextStepStage,
      sessionsThisWeek: g.sessionsThisWeek,
      plannedThisWeek: g.plannedThisWeek,
      steps: g.steps,
      resources: g.resources,
      roadmapId: g.roadmapId,
      priority: edit.priority,
      targetDate: edit.targetDate,
    );
  }

  @override
  Future<void> setStatus(String goalId, GoalLifecycle status) async {
    final archivedIndex = _archived.indexWhere((g) => g.id == goalId);
    if (archivedIndex >= 0) {
      _goals.insert(0, _archived.removeAt(archivedIndex).copyWith(status: GoalStatus.active));
      return;
    }
    final i = _goals.indexWhere((g) => g.id == goalId);
    if (status == GoalLifecycle.archived) {
      _archived.add(_goals.removeAt(i));
      return;
    }
    final ui = switch (status) {
      GoalLifecycle.active => GoalStatus.active,
      GoalLifecycle.completed => GoalStatus.completed,
      _ => GoalStatus.planned,
    };
    _goals[i] = _goals[i].copyWith(status: ui);
  }

  @override
  Future<void> deleteGoal(String goalId) async => _goals.removeWhere((g) => g.id == goalId);

  int _seq = 0;
  int _goalIndexFor(String roadmapId) => _goals.indexWhere((g) => (g.roadmapId ?? 'rm-${g.id}') == roadmapId);

  void _setSteps(String roadmapId, List<RoadmapStep> Function(List<RoadmapStep>) change) {
    final i = _goalIndexFor(roadmapId);
    final steps = change(_goals[i].steps);
    _goals[i] = withSteps(_goals[i], [
      for (final (n, s) in steps.indexed)
        RoadmapStep(
          id: s.id,
          number: n + 1,
          title: s.title,
          description: s.description,
          status: s.status,
          estimated: s.estimated,
          logged: s.logged,
          tasks: s.tasks,
          resources: s.resources,
          scheduledSessions: s.scheduledSessions,
          plannedSummary: s.plannedSummary,
          nextStepLabel: s.nextStepLabel,
        ),
    ], roadmapId: roadmapId);
  }

  @override
  Future<String> createRoadmap({required String goalId, required String title, String? description}) async {
    final i = _goals.indexWhere((g) => g.id == goalId);
    _goals[i] = withSteps(_goals[i], _goals[i].steps, roadmapId: 'rm-$goalId', roadmapTitle: title);
    return 'rm-$goalId';
  }

  @override
  Future<void> updateRoadmap({required String roadmapId, String? title, String? description}) async {}

  @override
  Future<void> deleteRoadmap(String roadmapId) async {}

  /// Saved resources, for assertions.
  final resources = <String, ResourceInput>{};

  @override
  Future<String> addResource(ResourceInput resource) async {
    final id = 'res-new-${_seq++}';
    resources[id] = resource;
    final link = LearningResource(
      id: id,
      title: resource.title ?? Uri.parse(resource.url!).host,
      meta: resource.type.label,
      icon: resource.type.icon,
      url: resource.url == null ? null : Uri.parse(resource.url!),
    );
    final i = _goals.indexWhere((g) => g.id == resource.goalId || g.steps.any((s) => s.id == resource.stepId));
    if (i >= 0) {
      _goals[i] = _goals[i].copyWith(
        resources: [..._goals[i].resources, link],
        steps: [
          for (final s in _goals[i].steps) s.id == resource.stepId ? s.copyWith(resources: [...s.resources, link]) : s,
        ],
      );
    }
    return id;
  }

  @override
  Future<void> deleteResource(String resourceId) async {
    resources.remove(resourceId);
    for (final (i, g) in _goals.indexed) {
      _goals[i] = g.copyWith(
        resources: [
          for (final r in g.resources)
            if (r.id != resourceId) r,
        ],
      );
    }
  }

  RoadmapStep _fromInput(String id, StepInput input, StepStatus status) => RoadmapStep(
    id: id,
    number: 0,
    title: input.title,
    description: input.description ?? '',
    status: status,
    estimated: Duration(minutes: input.estimatedMinutes ?? 0),
    logged: Duration.zero,
  );

  @override
  Future<void> addStep(String roadmapId, StepInput step) async =>
      _setSteps(roadmapId, (steps) => [...steps, _fromInput('step-new-${_seq++}', step, StepStatus.upcoming)]);

  @override
  Future<void> updateStep(String roadmapId, String stepId, StepInput step) async =>
      _setSteps(roadmapId, (steps) => [for (final s in steps) s.id == stepId ? _fromInput(s.id, step, s.status) : s]);

  @override
  Future<void> setStepProgress(String roadmapId, String stepId, StepProgress progress) async {
    final status = switch (progress) {
      StepProgress.completed => StepStatus.completed,
      StepProgress.skipped => StepStatus.skipped,
      StepProgress.todo => StepStatus.upcoming,
    };
    _setSteps(roadmapId, (steps) => [for (final s in steps) s.id == stepId ? s.copyWith(status: status) : s]);
  }

  @override
  Future<void> deleteStep(String roadmapId, String stepId) async => _setSteps(
    roadmapId,
    (steps) => [
      for (final s in steps)
        if (s.id != stepId) s,
    ],
  );

  @override
  Future<void> createStepTask({required String goalId, required String stepId, required String title}) async {
    final task = StepTaskItem(id: 'task-new-${_seq++}', title: title, subtitle: '45 min remaining');
    for (final (i, g) in _goals.indexed) {
      if (g.id != goalId) continue;
      _goals[i] = g.copyWith(
        steps: [
          for (final s in g.steps)
            if (s.id == stepId) s.copyWith(tasks: [...s.tasks, task]) else s,
        ],
      );
    }
  }

  @override
  Future<void> toggleStepTask({required String taskId, required bool completed, int actualMinutes = 0}) async {
    for (final (i, g) in _goals.indexed) {
      _goals[i] = g.copyWith(
        steps: [
          for (final s in g.steps)
            s.copyWith(
              tasks: [
                for (final t in s.tasks)
                  if (t.id == taskId) t.copyWith(completed: completed) else t,
              ],
            ),
        ],
      );
    }
  }

  List<GoalItem> _seed() {
    const sharedResources = [
      LearningResource(
        id: 'res-py-docs',
        title: 'Python Official Docs: Data Structures',
        meta: 'Documentation · Active review',
        icon: Symbols.menu_book,
      ),
      LearningResource(
        id: 'res-leetcode-trees',
        title: 'LeetCode Trees & Graphs Problem Set',
        meta: 'Problem set · 4 of 8 solved',
        icon: Symbols.code,
      ),
    ];

    const mlGoalSteps = [
      RoadmapStep(
        id: 'step-01',
        number: 1,
        title: 'Python Syntax & Foundations',
        description: 'Variables, generators, memory lifecycle, and object orientation primitives.',
        status: StepStatus.completed,
        estimated: Duration(hours: 3, minutes: 30),
        logged: Duration(hours: 3, minutes: 30),
      ),
      RoadmapStep(
        id: 'step-02',
        number: 2,
        title: 'Binary Search Trees Implementation',
        description:
            'Implement recursive binary search, tree traversals (in-order, pre-order, post-order), and node balance factor calculations.',
        status: StepStatus.current,
        estimated: Duration(hours: 4, minutes: 30),
        logged: Duration(hours: 1, minutes: 45),
        plannedSummary: '2 sessions (2h 45m)',
        sessionsPlannedCount: 2,
        adaptiveNote:
            'Tree Traversal Practice was moved to Friday to preserve your evening study window after lecture overtime.',
        dependsOnLabel: 'Step 01',
        nextStepLabel: 'Step 03',
        tasks: [
          StepTaskItem(
            id: 'task-bst-classes',
            title: 'Define Node and BinarySearchTree classes',
            subtitle: 'Completed · 45 min',
            completed: true,
          ),
          StepTaskItem(
            id: 'task-bst-insert',
            title: 'Recursive insertion & search algorithms',
            subtitle: 'Completed · 60 min',
            completed: true,
          ),
          StepTaskItem(
            id: 'task-bst-traversals',
            title: 'In-order, pre-order & post-order traversals',
            subtitle: 'Completed · 30 min',
            completed: true,
          ),
          StepTaskItem(
            id: 'task-bst-delete',
            title: 'Delete node operation & edge cases',
            subtitle: 'Scheduled Today · 45 min',
            isCurrent: true,
            badge: 'Today 17:00',
          ),
          StepTaskItem(
            id: 'task-bst-balance',
            title: 'Tree height and balance factor check',
            subtitle: 'Scheduled Tomorrow · 14:30 · 60 min',
          ),
          StepTaskItem(
            id: 'task-bst-leetcode',
            title: 'LeetCode: 5 practice tree traversal problems',
            subtitle: 'Scheduled Friday · 16:00 · 45 min',
          ),
        ],
        scheduledSessions: [
          ScheduledStepSession(
            taskId: 'task-bst-delete',
            title: 'Delete node operation & edge cases',
            timeLabel: 'Today · 17:00 – 17:45 (45 min)',
          ),
          ScheduledStepSession(
            taskId: 'task-bst-balance',
            title: 'Tree height and balance factor check',
            timeLabel: 'Tomorrow · 14:30 – 15:30 (1h)',
          ),
          ScheduledStepSession(
            taskId: 'task-bst-leetcode',
            title: 'LeetCode: 5 practice problems',
            timeLabel: 'Friday · 16:00 – 16:45 (45 min)',
          ),
        ],
        resources: sharedResources,
      ),
      RoadmapStep(
        id: 'step-03',
        number: 3,
        title: 'Linear Algebra & Vector Operations',
        description: 'Matrix transformations, dot products, and vectorized operations.',
        status: StepStatus.upcoming,
        estimated: Duration(hours: 3),
        logged: Duration.zero,
        sessionsPlannedCount: 2,
        dependsOnLabel: 'Step 02',
        nextStepLabel: 'Step 04',
      ),
      RoadmapStep(
        id: 'step-04',
        number: 4,
        title: 'NumPy & Pandas Data Pipeline',
        description: 'Cleaning structured datasets and computing correlation matrices.',
        status: StepStatus.upcoming,
        estimated: Duration(hours: 5),
        logged: Duration.zero,
        sessionsPlannedCount: 4,
      ),
      RoadmapStep(
        id: 'step-05',
        number: 5,
        title: 'Neural Network Architectures',
        description: 'Forward passes, backpropagation, and loss functions from scratch.',
        status: StepStatus.milestone,
        estimated: Duration(hours: 6),
        logged: Duration.zero,
      ),
    ];

    return [
      const GoalItem(
        id: 'goal-python-ml',
        title: 'Python & Machine Learning',
        shortTitle: 'Python & ML',
        description:
            'Master core concepts through practical modeling, neural network architectures, and backend implementation.',
        status: GoalStatus.active,
        priorityLabel: 'High priority',
        targetLabel: 'Target: Nov 30',
        roadmapTitle: 'Python to ML Foundations',
        completedSteps: 8,
        totalSteps: 20,
        nextStepTitle: 'Python: Binary Search Trees Implementation',
        nextStepStage: 'Stage 2 · Core Data Structures',
        sessionsThisWeek: 3,
        plannedThisWeek: Duration(hours: 4, minutes: 15),
        adaptiveNote:
            'A missed session was moved to Thursday so your target date of Nov 30 remains realistic and protected.',
        steps: mlGoalSteps,
        resources: [
          LearningResource(
            id: 'res-py-oop',
            title: 'Python Official Docs & OOP Spec',
            meta: 'Documentation · Active · 60% reviewed',
            icon: Symbols.menu_book,
          ),
          LearningResource(
            id: 'res-lc-trees',
            title: 'LeetCode Trees & Graphs Problem Set',
            meta: 'Problem set · Active · 8 of 15 solved',
            icon: Symbols.code,
          ),
          LearningResource(
            id: 'res-fastapi',
            title: 'FastAPI Backend Architecture Guide',
            meta: 'Reference book · Not started',
            icon: Symbols.auto_stories,
          ),
        ],
        upcomingWork: [
          UpcomingGoalWork(
            taskId: 'task-bst-delete',
            timeLabel: 'Today · 17:00 – 18:15 (1h 15m)',
            title: 'Python: Data Structures & OOP',
            stepTag: 'Step 02',
            isHighlighted: true,
          ),
          UpcomingGoalWork(
            taskId: 'task-bst-balance',
            timeLabel: 'Tomorrow · 14:30 – 16:00 (1h 30m)',
            title: 'Binary Search Trees Implementation',
            stepTag: 'Step 02',
          ),
          UpcomingGoalWork(
            taskId: 'task-bst-leetcode',
            timeLabel: 'Friday · 16:00 – 17:30 (1h 30m)',
            title: 'Tree Traversal Practice & Edge Cases',
          ),
        ],
      ),
      const GoalItem(
        id: 'goal-semester-exam',
        title: 'Semester Exam Preparation',
        shortTitle: 'Semester Exams',
        description: 'Comprehensive review and retention practice for core university engineering modules.',
        status: GoalStatus.active,
        priorityLabel: 'Normal priority',
        targetLabel: 'Target: Dec 15',
        roadmapTitle: 'Distributed Systems & Core Prep',
        completedSteps: 12,
        totalSteps: 18,
        nextStepTitle: 'ML Basics: Linear Algebra Refresh',
        nextStepStage: 'Stage 3 · Vectors & Matrices',
        sessionsThisWeek: 2,
        plannedThisWeek: Duration(hours: 2),
        steps: [
          RoadmapStep(
            id: 'step-exam-1',
            number: 1,
            title: 'ML Basics: Linear Algebra Refresh',
            description: 'Eigenvalues, matrix multiplication, and vector spaces.',
            status: StepStatus.current,
            estimated: Duration(hours: 2),
            logged: Duration(minutes: 45),
            plannedSummary: '2 sessions (2h 00m)',
            sessionsPlannedCount: 2,
            tasks: [
              StepTaskItem(
                id: 'task-linear-algebra',
                title: 'Vectors & matrix dot product drills',
                subtitle: 'Scheduled Today · 20:30 · 45 min',
                isCurrent: true,
                badge: 'Today 20:30',
              ),
            ],
          ),
        ],
      ),
      const GoalItem(
        id: 'goal-portfolio',
        title: 'Build Personal Portfolio',
        shortTitle: 'Portfolio',
        description: 'Design and ship a clean personal site highlighting engineering case studies.',
        status: GoalStatus.planned,
        priorityLabel: 'Planned',
        targetLabel: 'No target date',
        roadmapTitle: 'Design to Deploy',
        completedSteps: 1,
        totalSteps: 8,
        nextStepTitle: 'Portfolio architecture & wireframes',
        nextStepStage: 'Stage 1 · Structure',
        sessionsThisWeek: 0,
        plannedThisWeek: Duration.zero,
        queuedHint: '1 session queued for next week · Tap to activate',
      ),
      const GoalItem(
        id: 'goal-python-fundamentals',
        title: 'Python Fundamentals',
        shortTitle: 'Python Basics',
        description: 'Core syntax, data types, and standard library fluency.',
        status: GoalStatus.completed,
        priorityLabel: 'Completed',
        targetLabel: 'Completed Sep 12',
        roadmapTitle: 'Python Fundamentals',
        completedSteps: 14,
        totalSteps: 14,
        nextStepTitle: 'Completed',
        nextStepStage: 'All stages finished',
        sessionsThisWeek: 0,
        plannedThisWeek: Duration.zero,
        completedDateLabel: 'Completed Sep 12 · 14 of 14 steps',
      ),
    ];
  }
}
