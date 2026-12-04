import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../domain/goal_models.dart';

abstract interface class GoalsRepository {
  List<GoalItem> initialGoals();
}

// shortcut: dev fixture until FastAPI goals/roadmaps endpoints exist (PLANNING.md Phase 4–5).
final goalsRepositoryProvider = Provider<GoalsRepository>((_) => FixtureGoalsRepository());

final goalsProvider = NotifierProvider<GoalsNotifier, List<GoalItem>>(GoalsNotifier.new);

class GoalsNotifier extends Notifier<List<GoalItem>> {
  @override
  List<GoalItem> build() => ref.watch(goalsRepositoryProvider).initialGoals();

  GoalItem? goalById(String id) => state.where((g) => g.id == id).firstOrNull;

  RoadmapStep? stepById(String goalId, String stepId) =>
      goalById(goalId)?.steps.where((s) => s.id == stepId).firstOrNull;

  void addGoal({required String title, String priorityLabel = 'Normal priority', String targetLabel = 'Target: Dec 30'}) {
    final trimmed = title.trim();
    if (trimmed.isEmpty) return;
    final id = 'goal-${DateTime.now().millisecondsSinceEpoch}';
    state = [
      GoalItem(
        id: id,
        title: trimmed,
        shortTitle: trimmed.length > 18 ? '${trimmed.substring(0, 18)}…' : trimmed,
        description: 'Custom goal added to your active workspace.',
        status: GoalStatus.active,
        priorityLabel: priorityLabel,
        targetLabel: targetLabel,
        roadmapTitle: trimmed,
        completedSteps: 0,
        totalSteps: 4,
        nextStepTitle: 'Outline milestones & first tasks',
        nextStepStage: 'Stage 1 · Getting started',
        sessionsThisWeek: 1,
        plannedThisWeek: const Duration(minutes: 45),
      ),
      ...state,
    ];
  }

  void toggleGoalStatus(String goalId, GoalStatus status) {
    state = [for (final g in state) g.id == goalId ? g.copyWith(status: status) : g];
  }

  void toggleStepComplete(String goalId, String stepId) {
    state = [
      for (final g in state)
        if (g.id == goalId) _completeStepInGoal(g, stepId) else g,
    ];
  }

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

  void toggleTask(String goalId, String stepId, String taskId) {
    state = [
      for (final g in state)
        if (g.id == goalId)
          g.copyWith(
            steps: [
              for (final s in g.steps)
                if (s.id == stepId)
                  s.copyWith(
                    tasks: [
                      for (final t in s.tasks) t.id == taskId ? t.copyWith(completed: !t.completed) : t,
                    ],
                  )
                else
                  s,
            ],
          )
        else
          g,
    ];
  }

  void addTaskToStep(String goalId, String stepId, String title) {
    final trimmed = title.trim();
    if (trimmed.isEmpty) return;
    state = [
      for (final g in state)
        if (g.id == goalId)
          g.copyWith(
            steps: [
              for (final s in g.steps)
                if (s.id == stepId)
                  s.copyWith(
                    tasks: [
                      ...s.tasks,
                      StepTaskItem(
                        id: 'task-${DateTime.now().millisecondsSinceEpoch}',
                        title: trimmed,
                        subtitle: 'Unscheduled · 45 min estimate',
                      ),
                    ],
                  )
                else
                  s,
            ],
          )
        else
          g,
    ];
  }
}

class FixtureGoalsRepository implements GoalsRepository {
  @override
  List<GoalItem> initialGoals() {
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
