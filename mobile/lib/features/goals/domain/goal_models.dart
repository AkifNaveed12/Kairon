import 'package:flutter/widgets.dart';

enum GoalStatus { active, planned, completed }

enum StepStatus { completed, current, upcoming, milestone, skipped }

@immutable
class LearningResource {
  const LearningResource({
    required this.id,
    required this.title,
    required this.meta,
    required this.icon,
    this.url,
  });

  final String id;
  final String title;
  final String meta;
  final IconData icon;
  final Uri? url;
}

@immutable
class StepTaskItem {
  const StepTaskItem({
    required this.id,
    required this.title,
    required this.subtitle,
    this.completed = false,
    this.isCurrent = false,
    this.badge,
  });

  final String id;
  final String title;
  final String subtitle;
  final bool completed;
  final bool isCurrent;
  final String? badge;

  StepTaskItem copyWith({bool? completed, bool? isCurrent}) => StepTaskItem(
    id: id,
    title: title,
    subtitle: subtitle,
    completed: completed ?? this.completed,
    isCurrent: isCurrent ?? this.isCurrent,
    badge: badge,
  );
}

@immutable
class ScheduledStepSession {
  const ScheduledStepSession({
    required this.taskId,
    required this.title,
    required this.timeLabel,
    this.statusLabel = 'Planned',
  });

  final String taskId;
  final String title;
  final String timeLabel;
  final String statusLabel;
}

@immutable
class RoadmapStep {
  const RoadmapStep({
    required this.id,
    required this.number,
    required this.title,
    required this.description,
    required this.status,
    required this.estimated,
    required this.logged,
    this.plannedSummary,
    this.sessionsPlannedCount = 0,
    this.adaptiveNote,
    this.dependsOnLabel,
    this.nextStepLabel,
    this.tasks = const [],
    this.scheduledSessions = const [],
    this.resources = const [],
  });

  final String id;
  final int number;
  final String title;
  final String description;
  final StepStatus status;
  final Duration estimated;
  final Duration logged;
  final String? plannedSummary;
  final int sessionsPlannedCount;
  final String? adaptiveNote;
  final String? dependsOnLabel;
  final String? nextStepLabel;
  final List<StepTaskItem> tasks;
  final List<ScheduledStepSession> scheduledSessions;
  final List<LearningResource> resources;

  int get completedTaskCount => tasks.where((t) => t.completed).length;

  RoadmapStep copyWith({
    StepStatus? status,
    Duration? logged,
    List<StepTaskItem>? tasks,
    List<LearningResource>? resources,
  }) => RoadmapStep(
    id: id,
    number: number,
    title: title,
    description: description,
    status: status ?? this.status,
    estimated: estimated,
    logged: logged ?? this.logged,
    plannedSummary: plannedSummary,
    sessionsPlannedCount: sessionsPlannedCount,
    adaptiveNote: adaptiveNote,
    dependsOnLabel: dependsOnLabel,
    nextStepLabel: nextStepLabel,
    tasks: tasks ?? this.tasks,
    scheduledSessions: scheduledSessions,
    resources: resources ?? this.resources,
  );
}

@immutable
class UpcomingGoalWork {
  const UpcomingGoalWork({
    required this.taskId,
    required this.timeLabel,
    required this.title,
    this.stepTag,
    this.isHighlighted = false,
  });

  final String taskId;
  final String timeLabel;
  final String title;
  final String? stepTag;
  final bool isHighlighted;
}

@immutable
class GoalItem {
  const GoalItem({
    required this.id,
    required this.title,
    required this.shortTitle,
    required this.description,
    required this.status,
    required this.priorityLabel,
    required this.targetLabel,
    required this.roadmapTitle,
    required this.completedSteps,
    required this.totalSteps,
    required this.nextStepTitle,
    required this.nextStepStage,
    required this.sessionsThisWeek,
    required this.plannedThisWeek,
    this.adaptiveNote,
    this.steps = const [],
    this.resources = const [],
    this.upcomingWork = const [],
    this.queuedHint,
    this.completedDateLabel,
    this.roadmapId,
    this.priority = 'normal',
    this.targetDate,
    this.weeklyTargetMinutes,
  });

  /// Hours per week Kairon protects for this goal, moving missed time into the rest of the week.
  final int? weeklyTargetMinutes;

  final String id;
  final String title;
  final String shortTitle;
  final String description;
  final GoalStatus status;
  final String priorityLabel;
  final String targetLabel;
  final String roadmapTitle;
  final int completedSteps;
  final int totalSteps;
  final String nextStepTitle;
  final String nextStepStage;
  final int sessionsThisWeek;
  final Duration plannedThisWeek;
  final String? adaptiveNote;
  final List<RoadmapStep> steps;
  final List<LearningResource> resources;
  final List<UpcomingGoalWork> upcomingWork;
  final String? queuedHint;
  final String? completedDateLabel;

  /// The goal's roadmap on the server (planning.md Phase 4); null until the first step or roadmap is added.
  final String? roadmapId;

  /// Raw server values, for the edit sheet.
  final String priority;
  final DateTime? targetDate;

  int get percent => totalSteps == 0 ? 0 : ((completedSteps / totalSteps) * 100).round();

  GoalItem copyWith({
    GoalStatus? status,
    int? completedSteps,
    String? nextStepTitle,
    List<RoadmapStep>? steps,
    List<LearningResource>? resources,
  }) => GoalItem(
    id: id,
    title: title,
    shortTitle: shortTitle,
    description: description,
    status: status ?? this.status,
    priorityLabel: priorityLabel,
    targetLabel: targetLabel,
    roadmapTitle: roadmapTitle,
    completedSteps: completedSteps ?? this.completedSteps,
    totalSteps: totalSteps,
    nextStepTitle: nextStepTitle ?? this.nextStepTitle,
    nextStepStage: nextStepStage,
    sessionsThisWeek: sessionsThisWeek,
    plannedThisWeek: plannedThisWeek,
    adaptiveNote: adaptiveNote,
    steps: steps ?? this.steps,
    resources: resources ?? this.resources,
    upcomingWork: upcomingWork,
    queuedHint: queuedHint,
    completedDateLabel: completedDateLabel,
    roadmapId: roadmapId,
    priority: priority,
    targetDate: targetDate,
  );
}

/// Weekly-hours choices for a goal; null means no weekly target (planned from its tasks alone).
const weeklyTargetOptions = <int?>[null, 120, 180, 300, 420, 600, 840];

String weeklyTargetLabel(int? minutes) => minutes == null
    ? 'No weekly target'
    : '${minutes % 60 == 0 ? minutes ~/ 60 : (minutes / 60).toStringAsFixed(1)} h / week';
