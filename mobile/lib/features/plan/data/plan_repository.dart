import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utilities/date_time_utils.dart';
import '../../onboarding/domain/onboarding_models.dart';
import '../domain/plan_models.dart';

/// The app's only way to get a plan. The Python scheduler owns scheduling
/// (IDEA.md §3.6); Flutter only displays what this returns.
abstract interface class PlanRepository {
  Stream<GenerationProgress> generate(OnboardingDraft draft);
  Future<TodayPlan> today();
  Future<WeekPlan> week(DateTime weekStart);
}

// shortcut: dev fixture until the FastAPI scheduler endpoints exist (PLANNING.md Phase 9); swap for an API-backed repository.
final planRepositoryProvider = Provider<PlanRepository>((_) => FixturePlanRepository());

final todayPlanProvider = FutureProvider.autoDispose<TodayPlan>((ref) => ref.watch(planRepositoryProvider).today());
final weekPlanProvider = FutureProvider.family.autoDispose<WeekPlan, DateTime>(
  (ref, weekStart) => ref.watch(planRepositoryProvider).week(weekStart),
);

/// Deterministic sample week matching the approved Stitch screens. Not a scheduler.
class FixturePlanRepository implements PlanRepository {
  FixturePlanRepository({DateTime Function()? clock, this.stageDelay = const Duration(milliseconds: 900)})
    : _now = clock ?? DateTime.now;

  final DateTime Function() _now;
  final Duration stageDelay;

  @override
  Stream<GenerationProgress> generate(OnboardingDraft draft) async* {
    for (final stage in GenerationStage.values) {
      yield GenerationProgress(stage);
      await Future<void>.delayed(stageDelay);
    }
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
