import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utilities/date_time_utils.dart';
import '../../onboarding/domain/onboarding_models.dart';
import '../domain/plan_models.dart';

/// The app's only way to get a plan. The Python scheduler owns scheduling
/// (IDEA.md §3.6); Flutter only displays what this returns.
abstract interface class PlanRepository {
  Stream<GenerationProgress> generate(OnboardingDraft draft);
  Future<TodayPlan> today();
}

// shortcut: dev fixture until the FastAPI scheduler endpoints exist (PLANNING.md Phase 9); swap for an API-backed repository.
final planRepositoryProvider = Provider<PlanRepository>((_) => FixturePlanRepository());

final todayPlanProvider = FutureProvider.autoDispose<TodayPlan>((ref) => ref.watch(planRepositoryProvider).today());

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
      today: _day(today, live: true),
      tomorrow: _day(today.add(const Duration(days: 1))),
      change: 'ML study moved to 8:30 PM to preserve your commute buffer.',
    );
  }

  DayPlan _day(DateTime d, {bool live = false}) {
    DateTime at(int h, [int m = 0]) => DateTime(d.year, d.month, d.day, h, m);
    final weekday = d.weekday <= DateTime.friday;
    return DayPlan(
      date: d,
      blocks: [
        if (weekday) ...[
          ScheduleBlock(
            title: 'University Lectures & Labs',
            context: 'Academic core · Campus',
            kind: BlockKind.fixed,
            start: at(9),
            end: at(15, 30),
            status: live ? BlockStatus.completed : BlockStatus.upcoming,
          ),
          ScheduleBlock(title: 'Commute & Personal Buffer', kind: BlockKind.buffer, start: at(15, 30), end: at(17)),
        ],
        ScheduleBlock(
          title: 'Python: Data Structures & OOP',
          context: 'Roadmap: Python to ML Foundations · Stage 1',
          resource: 'Python Official Docs',
          kind: BlockKind.session,
          start: at(17),
          end: at(18, 15),
          status: live ? BlockStatus.current : BlockStatus.upcoming,
        ),
        ScheduleBlock(
          title: 'Gym & Recovery',
          context: 'Physical health · Off-screen',
          kind: BlockKind.fixed,
          start: at(18, 30),
          end: at(19, 45),
        ),
        if (weekday)
          ScheduleBlock(
            title: 'ML Basics: Linear Algebra Refresh',
            context: 'Roadmap: Python to ML Foundations',
            kind: BlockKind.session,
            start: at(20, 30),
            end: at(21, 15),
          ),
      ],
    );
  }
}
