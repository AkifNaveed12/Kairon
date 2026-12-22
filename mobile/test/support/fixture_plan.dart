import 'package:flutter/foundation.dart';
import 'package:kairon/core/utilities/date_time_utils.dart';
import 'package:kairon/features/onboarding/domain/onboarding_models.dart';
import 'package:kairon/features/plan/data/plan_repository.dart';
import 'package:kairon/features/plan/domain/plan_models.dart';

/// Deterministic sample week matching the approved Stitch screens. Used by widget tests.
class FixturePlanRepository implements PlanRepository {
  FixturePlanRepository({
    DateTime Function()? clock,
    this.stageDelay = const Duration(milliseconds: 900),
    this.onGenerateComplete,
  }) : _now = clock ?? DateTime.now;

  final DateTime Function() _now;
  final Duration stageDelay;
  final VoidCallback? onGenerateComplete;
  final Set<String> lockedBlockIds = {};
  final Set<String> missedBlockIds = {};
  final Set<String> completedBlockIds = {};
  final Map<String, int> partialMinutesByBlock = {};
  final List<String> movedBlockIds = [];
  int rescheduleCalls = 0;

  @override
  Future<void> setBlockLocked(String blockId, {required bool locked, int? version, int? planningVersion}) async {
    if (locked) {
      lockedBlockIds.add(blockId);
    } else {
      lockedBlockIds.remove(blockId);
    }
  }

  @override
  Future<void> moveBlock(
    String blockId, {
    required DateTime start,
    required DateTime end,
    int? version,
    int? planningVersion,
  }) async {
    movedBlockIds.add(blockId);
  }

  @override
  Future<void> completeBlock(String blockId, {int? actualMinutes, int? version, int? planningVersion}) async {
    completedBlockIds.add(blockId);
  }

  @override
  Future<void> partialBlock(
    String blockId, {
    required int actualMinutes,
    int? version,
    int? planningVersion,
  }) async {
    partialMinutesByBlock[blockId] = actualMinutes;
  }

  @override
  Future<void> missBlock(String blockId, {String? reason, int? version, int? planningVersion}) async {
    missedBlockIds.add(blockId);
  }

  @override
  Future<List<ScheduleChangeItem>> changes({DateTime? since, int limit = 20}) async {
    final now = _now();
    return [
      ScheduleChangeItem(
        id: 'chg-1',
        scheduleRunId: 'run-1',
        blockId: 'task-bst-delete',
        taskId: 'task-bst-delete',
        taskTitle: 'Tree height & balance check',
        action: 'moved',
        beforeStart: DateTime(now.year, now.month, now.day, 16),
        beforeEnd: DateTime(now.year, now.month, now.day, 16, 45),
        afterStart: DateTime(now.year, now.month, now.day, 20, 45),
        afterEnd: DateTime(now.year, now.month, now.day, 21, 30),
        reason: 'Moved from 16:00 → 20:45 after your last session.',
        createdAt: now,
      ),
    ];
  }

  @override
  Future<void> generateWeek(DateTime weekStart) async {}

  @override
  Future<void> reschedule({
    DateTime? start,
    DateTime? end,
    String reason = 'manual',
    String? taskId,
    int? planningVersion,
  }) async {
    rescheduleCalls += 1;
  }

  int catchUpResult = 0;

  @override
  Future<int> catchUp() async => catchUpResult;

  @override
  Stream<GenerationProgress> generate(OnboardingDraft draft) async* {
    for (final stage in GenerationStage.values) {
      yield GenerationProgress(stage);
      await Future<void>.delayed(stageDelay);
    }
    onGenerateComplete?.call();
    final monday = startOfWeek(_now());
    yield GenerationProgress(
      GenerationStage.plan,
      WeekPlan(
        days: [for (var i = 0; i < 7; i++) _day(monday.add(Duration(days: i)))],
        activeGoals: draft.goals.isEmpty ? 1 : draft.goals.length,
      ),
    );
  }

  @override
  Future<TodayPlan> today() async {
    final now = _now();
    final today = DateTime(now.year, now.month, now.day);
    return TodayPlan(
      today: _defaultDay(today, live: true),
      tomorrow: _day(today.add(const Duration(days: 1))),
      change: 'ML study moved to 8:30 PM to preserve your commute buffer.',
      adaptiveHeadline: 'Plan updated after your last session',
      adaptiveBody:
          'Your 42m session on BST Node Deletion was logged. The remaining 60m of edge case testing has been redistributed without changing your fixed commitments.',
      adjustments: const [
        AdaptiveAdjustment(
          title: 'Tree height & balance check',
          detail: 'Moved from 16:00 → 20:45',
          durationLabel: '45 min',
        ),
        AdaptiveAdjustment(
          title: 'BST edge case testing',
          detail: 'Moved to Tomorrow at 14:30',
          durationLabel: '45 min',
        ),
        AdaptiveAdjustment(
          title: 'Delete node operation',
          detail: 'Logged 42m completed in session',
          durationLabel: '42 min',
        ),
      ],
    );
  }

  @override
  Future<WeekPlan> week(DateTime weekStart) async {
    final now = _now();
    final today = DateTime(now.year, now.month, now.day);
    final mon = startOfWeek(weekStart);
    return WeekPlan(
      days: [
        for (var i = 0; i < 7; i++)
          _day(
            mon.add(Duration(days: i)),
            live: mon.add(Duration(days: i)) == today,
          ),
      ],
      activeGoals: 3,
      change: 'Tuesday study block adjusted by +15m to absorb lecture overtime. Next review on Thursday.',
      roadmapTitle: 'Python & ML Roadmap',
      roadmapMeta: 'Target Nov 30 · On schedule (14h remaining)',
      updatedJustNow: true,
    );
  }

  DayPlan _day(DateTime d, {bool live = false}) {
    DateTime at(int h, [int m = 0]) => DateTime(d.year, d.month, d.day, h, m);
    final wd = d.weekday;
    if (wd == DateTime.tuesday) {
      return DayPlan(
        date: d,
        blocks: [
          ScheduleBlock(
            title: 'University Lectures',
            context: 'Faculty Campus',
            tag: 'Faculty Campus',
            kind: BlockKind.fixed,
            start: at(9),
            end: at(13),
            status: live ? BlockStatus.completed : BlockStatus.upcoming,
          ),
          ScheduleBlock(
            id: 'task-bst-delete',
            title: 'Python: Binary Search Trees Implementation',
            context: 'Roadmap: Data Structures · Stage 2',
            tag: 'Target: Nov 30',
            kind: BlockKind.session,
            start: at(14, 30),
            end: at(16),
            status: live ? BlockStatus.current : BlockStatus.upcoming,
          ),
          ScheduleBlock(
            title: 'Grocery Run & Meal Prep',
            tag: 'Personal',
            kind: BlockKind.fixed,
            start: at(17, 30),
            end: at(18, 30),
          ),
          ScheduleBlock(
            id: 'task-cs50-review',
            title: 'CS50 Problem Set 3 Review',
            context: 'CS50 Harvard Online Coursework',
            tag: 'Review',
            kind: BlockKind.session,
            start: at(19, 30),
            end: at(20),
          ),
        ],
      );
    }
    if (wd == DateTime.wednesday) {
      return DayPlan(
        date: d,
        milestone: 'Milestone: Stage 1 Python Fundamentals wrap-up',
        blocks: [
          ScheduleBlock(
            title: 'Lab: Distributed Systems',
            tag: 'Eng Building',
            kind: BlockKind.fixed,
            start: at(10),
            end: at(14),
            status: live ? BlockStatus.completed : BlockStatus.upcoming,
          ),
          ScheduleBlock(
            id: 'task-numpy-practice',
            title: 'NumPy Array Operations Practice',
            context: 'Roadmap: Data Analysis & Manipulation',
            tag: 'Focused',
            kind: BlockKind.session,
            start: at(16),
            end: at(17, 45),
            status: live ? BlockStatus.current : BlockStatus.upcoming,
          ),
          ScheduleBlock(
            id: 'task-retention-quiz',
            title: 'Weekly Knowledge Retention Quiz',
            context: 'Self-assessment · Active recall',
            tag: 'Self-check',
            kind: BlockKind.session,
            start: at(20),
            end: at(20, 30),
          ),
        ],
      );
    }
    return _defaultDay(d, live: live);
  }

  DayPlan _defaultDay(DateTime d, {bool live = false}) {
    DateTime at(int h, [int m = 0]) => DateTime(d.year, d.month, d.day, h, m);
    final weekday = d.weekday <= DateTime.friday;
    return DayPlan(
      date: d,
      blocks: [
        if (weekday) ...[
          ScheduleBlock(
            title: 'University Lectures & Labs',
            context: 'Main Campus · Hall B & Computer Lab 3',
            kind: BlockKind.fixed,
            start: at(9),
            end: at(15, 30),
            status: live ? BlockStatus.completed : BlockStatus.upcoming,
          ),
          ScheduleBlock(
            title: 'Commute & Personal Buffer',
            tag: 'Buffer',
            kind: BlockKind.buffer,
            start: at(15, 30),
            end: at(17),
          ),
        ],
        ScheduleBlock(
          id: 'task-bst-delete',
          title: 'Python: Data Structures & OOP',
          context: 'Goal: Python to ML Foundations · Stage 1',
          resource: 'Python Official Docs & LeetCode Arrays',
          kind: BlockKind.session,
          start: at(17),
          end: at(18, 15),
          status: live ? BlockStatus.current : BlockStatus.upcoming,
        ),
        ScheduleBlock(
          title: 'Gym & Recovery',
          context: 'Physical health · Off-screen',
          tag: 'Off-screen',
          kind: BlockKind.fixed,
          start: at(18, 30),
          end: at(19, 45),
        ),
        if (weekday)
          ScheduleBlock(
            id: 'task-linear-algebra',
            title: 'Tree height & balance factor check',
            context: 'Goal: Semester Exam Prep · Vectors & Matrices',
            kind: BlockKind.session,
            isRescheduled: true,
            rescheduleNote: 'Moved from 16:00 to protect lecture overtime',
            start: at(20, 45),
            end: at(21, 30),
          ),
      ],
    );
  }
}
