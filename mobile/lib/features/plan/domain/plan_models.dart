import 'package:flutter/foundation.dart';

/// DESIGN.md §9.5 — what a block on the timeline represents.
enum BlockKind { fixed, buffer, session }

enum BlockStatus { upcoming, current, completed, missed }

@immutable
class ScheduleBlock {
  const ScheduleBlock({
    this.id,
    this.taskId,
    required this.title,
    required this.kind,
    required this.start,
    required this.end,
    this.context,
    this.resource,
    this.tag,
    this.status = BlockStatus.upcoming,
    this.isLocked = false,
    this.isRescheduled = false,
    this.rescheduleNote,
    this.completedNote,
    this.version = 1,
  });

  final String? id;
  final String? taskId;
  final String title;
  final BlockKind kind;
  final DateTime start;
  final DateTime end;
  final String? context;
  final String? resource;
  final String? tag;
  final BlockStatus status;
  final bool isLocked;
  final bool isRescheduled;
  final String? rescheduleNote;
  final String? completedNote;
  final int version;

  Duration get duration => end.difference(start);
}

@immutable
class DayPlan {
  const DayPlan({required this.date, required this.blocks, this.milestone});

  final DateTime date;
  final List<ScheduleBlock> blocks;
  final String? milestone;

  /// Sessions still in the plan; missed ones stay visible in the timeline but don't count as planned work.
  Iterable<ScheduleBlock> get sessions =>
      blocks.where((b) => b.kind == BlockKind.session && b.status != BlockStatus.missed);
  Duration get plannedTime => sessions.fold(Duration.zero, (sum, b) => sum + b.duration);
  int get completedSessions => sessions.where((b) => b.status == BlockStatus.completed).length;
  ScheduleBlock? get current => sessions.where((b) => b.status == BlockStatus.current).firstOrNull;
  ScheduleBlock? get nextUp => sessions.where((b) => b.status == BlockStatus.upcoming).firstOrNull;
}

@immutable
class WeekPlan {
  const WeekPlan({
    required this.days,
    required this.activeGoals,
    this.change,
    this.roadmapTitle,
    this.roadmapMeta,
    this.primaryGoalId,
    this.updatedJustNow = false,
    this.planningVersion,
  });

  final List<DayPlan> days;
  final int activeGoals;
  final String? change;
  final String? roadmapTitle;
  final String? roadmapMeta;
  final String? primaryGoalId;
  final bool updatedJustNow;
  final int? planningVersion;

  int get sessionCount => days.fold(0, (n, d) => n + d.sessions.length);
  Duration get plannedTime => days.fold(Duration.zero, (sum, d) => sum + d.plannedTime);
}

@immutable
class AdaptiveAdjustment {
  const AdaptiveAdjustment({
    required this.title,
    required this.detail,
    required this.durationLabel,
  });

  final String title;
  final String detail;
  final String durationLabel;
}

@immutable
class ScheduleChangeItem {
  const ScheduleChangeItem({
    required this.id,
    required this.scheduleRunId,
    required this.action,
    required this.reason,
    required this.createdAt,
    this.blockId,
    this.taskId,
    this.taskTitle,
    this.beforeStart,
    this.beforeEnd,
    this.afterStart,
    this.afterEnd,
  });

  final String id;
  final String scheduleRunId;
  final String? blockId;
  final String? taskId;
  final String? taskTitle;
  final String action;
  final DateTime? beforeStart;
  final DateTime? beforeEnd;
  final DateTime? afterStart;
  final DateTime? afterEnd;
  final String reason;
  final DateTime createdAt;

  Duration? get duration {
    if (afterStart != null && afterEnd != null) return afterEnd!.difference(afterStart!);
    if (beforeStart != null && beforeEnd != null) return beforeEnd!.difference(beforeStart!);
    return null;
  }
}

@immutable
class TodayPlan {
  const TodayPlan({
    required this.today,
    required this.tomorrow,
    this.change,
    this.adaptiveHeadline,
    this.adaptiveBody,
    this.adjustments = const [],
    this.planningVersion,
  });

  final DayPlan today;
  final DayPlan tomorrow;

  /// One-line reason the scheduler moved something; null when nothing materially changed.
  final String? change;
  final String? adaptiveHeadline;
  final String? adaptiveBody;
  final List<AdaptiveAdjustment> adjustments;
  final int? planningVersion;
}

/// The real phases of first-plan generation (DESIGN.md §11: never claim work that isn't happening).
enum GenerationStage {
  goals('Understanding your goals', 'Active priorities verified'),
  schedule('Checking your schedule', 'Non-negotiable blocks protected'),
  roadmap('Organizing your roadmap', 'Pacing stages & prerequisite milestones'),
  time('Finding realistic time', 'Matching study blocks to energy windows'),
  plan('Creating your plan', 'Building your adaptive first week');

  const GenerationStage(this.title, this.detail);
  final String title;
  final String detail;
}

/// Progress of a generation job: the stage being worked on, and the plan once done.
@immutable
class GenerationProgress {
  const GenerationProgress(this.stage, [this.plan]);
  final GenerationStage stage;
  final WeekPlan? plan;
}
