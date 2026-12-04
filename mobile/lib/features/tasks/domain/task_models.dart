import 'package:flutter/foundation.dart';

import '../../goals/domain/goal_models.dart';

@immutable
class TaskChecklistItem {
  const TaskChecklistItem({
    required this.id,
    required this.title,
    this.subtitle = '',
    this.completed = false,
    this.isNext = false,
    this.position = 0,
  });

  final String id;
  final String title;
  final String subtitle;
  final bool completed;
  final bool isNext;
  final int position;

  TaskChecklistItem copyWith({bool? completed, bool? isNext}) => TaskChecklistItem(
    id: id,
    title: title,
    subtitle: subtitle,
    completed: completed ?? this.completed,
    isNext: isNext ?? this.isNext,
    position: position,
  );
}

@immutable
class TaskDetail {
  const TaskDetail({
    required this.id,
    required this.eyebrow,
    required this.breadcrumb,
    required this.statusLabel,
    required this.title,
    required this.sessionTimeLabel,
    required this.plannedDuration,
    required this.sessionSubtitle,
    required this.syncReason,
    required this.scope,
    required this.checklist,
    required this.resources,
    this.goalId,
    this.roadmapItemId,
    this.status = 'todo',
    this.originalEstimateMinutes = 45,
    this.remainingMinutes = 45,
    this.actualMinutes = 0,
    this.version = 1,
    this.note,
    this.dependsOn,
    this.nextTask,
  });

  final String id;
  final String? goalId;
  final String? roadmapItemId;
  final String status;
  final int originalEstimateMinutes;
  final int remainingMinutes;
  final int actualMinutes;
  final int version;
  final String eyebrow;
  final String breadcrumb;
  final String statusLabel;
  final String title;
  final String sessionTimeLabel;
  final Duration plannedDuration;
  final String sessionSubtitle;
  final String syncReason;
  final String scope;
  final List<TaskChecklistItem> checklist;
  final List<LearningResource> resources;
  final String? note;
  final String? dependsOn;
  final String? nextTask;

  int get completedChecklistCount => checklist.where((c) => c.completed).length;

  TaskDetail copyWith({
    String? status,
    String? statusLabel,
    int? remainingMinutes,
    int? actualMinutes,
    int? version,
    List<TaskChecklistItem>? checklist,
    String? note,
    String? dependsOn,
  }) => TaskDetail(
    id: id,
    goalId: goalId,
    roadmapItemId: roadmapItemId,
    status: status ?? this.status,
    originalEstimateMinutes: originalEstimateMinutes,
    remainingMinutes: remainingMinutes ?? this.remainingMinutes,
    actualMinutes: actualMinutes ?? this.actualMinutes,
    version: version ?? this.version,
    eyebrow: eyebrow,
    breadcrumb: breadcrumb,
    statusLabel: statusLabel ?? this.statusLabel,
    title: title,
    sessionTimeLabel: sessionTimeLabel,
    plannedDuration: Duration(minutes: (remainingMinutes ?? this.remainingMinutes) > 0 ? (remainingMinutes ?? this.remainingMinutes) : originalEstimateMinutes),
    sessionSubtitle: sessionSubtitle,
    syncReason: syncReason,
    scope: scope,
    checklist: checklist ?? this.checklist,
    resources: resources,
    note: note ?? this.note,
    dependsOn: dependsOn ?? this.dependsOn,
    nextTask: nextTask,
  );
}
