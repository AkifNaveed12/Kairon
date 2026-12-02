import 'package:flutter/foundation.dart';

import '../../goals/domain/goal_models.dart';

@immutable
class TaskChecklistItem {
  const TaskChecklistItem({
    required this.id,
    required this.title,
    required this.subtitle,
    this.completed = false,
    this.isNext = false,
  });

  final String id;
  final String title;
  final String subtitle;
  final bool completed;
  final bool isNext;

  TaskChecklistItem copyWith({bool? completed, bool? isNext}) => TaskChecklistItem(
    id: id,
    title: title,
    subtitle: subtitle,
    completed: completed ?? this.completed,
    isNext: isNext ?? this.isNext,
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
    this.note,
    this.dependsOn,
    this.nextTask,
  });

  final String id;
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
    List<TaskChecklistItem>? checklist,
    String? note,
  }) => TaskDetail(
    id: id,
    eyebrow: eyebrow,
    breadcrumb: breadcrumb,
    statusLabel: statusLabel,
    title: title,
    sessionTimeLabel: sessionTimeLabel,
    plannedDuration: plannedDuration,
    sessionSubtitle: sessionSubtitle,
    syncReason: syncReason,
    scope: scope,
    checklist: checklist ?? this.checklist,
    resources: resources,
    note: note ?? this.note,
    dependsOn: dependsOn,
    nextTask: nextTask,
  );
}
