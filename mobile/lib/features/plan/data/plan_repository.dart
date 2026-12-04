import 'dart:async';
import 'dart:math';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/networking/api_client.dart';
import '../../../core/utilities/date_time_utils.dart';
import '../../goals/data/goals_repository.dart';
import '../../goals/domain/goal_models.dart';
import '../../onboarding/domain/onboarding_models.dart';
import '../domain/plan_models.dart';

/// The app's only way to get a plan. The Python scheduler owns scheduling
/// (IDEA.md §3.6); Flutter only displays what this returns.
abstract interface class PlanRepository {
  Stream<GenerationProgress> generate(OnboardingDraft draft);
  Future<TodayPlan> today();
  Future<WeekPlan> week(DateTime weekStart);
  Future<void> setBlockLocked(String blockId, {required bool locked});
  Future<void> generateWeek(DateTime weekStart);
}

final planRepositoryProvider = Provider<PlanRepository>((ref) => ApiPlanRepository(ref.watch(apiClientProvider)));

final todayPlanProvider = FutureProvider.autoDispose<TodayPlan>((ref) => ref.watch(planRepositoryProvider).today());
final weekPlanProvider = FutureProvider.family.autoDispose<WeekPlan, DateTime>(
  (ref, weekStart) => ref.watch(planRepositoryProvider).week(weekStart),
);

class ApiPlanRepository implements PlanRepository {
  ApiPlanRepository(this._api);

  final Dio _api;

  @override
  Stream<GenerationProgress> generate(OnboardingDraft draft) async* {
    final key = _idempotencyKey();
    final res = await _guard(
      () => _api.post<Map<String, dynamic>>(
        '/onboarding/complete',
        options: Options(headers: {'Idempotency-Key': key}),
        data: {
          if (draft.domains.isNotEmpty) 'domains': [for (final d in draft.domains) d.name],
          'goals': [
            for (final g in draft.goals)
              if (g.id == null)
                {
                  'title': g.title,
                  'priority': g.priority.name,
                  if (g.category != null) 'category': g.category!.name,
                },
          ],
        },
      ),
    );

    final jobId = res.data!['job_id'] as String;
    yield const GenerationProgress(GenerationStage.goals);

    while (true) {
      final jobRes = await _guard(() => _api.get<Map<String, dynamic>>('/jobs/$jobId'));
      final job = jobRes.data!;
      final status = job['status'] as String;
      final stage = _stageFromName(job['stage'] as String?);
      if (status == 'succeeded') {
        final plan = await week(startOfWeek(DateTime.now()));
        yield GenerationProgress(GenerationStage.plan, plan);
        return;
      }
      if (status == 'failed' || status == 'dead') {
        throw ApiException('JOB_FAILED', job['error'] as String? ?? 'Couldn’t generate your plan.');
      }
      yield GenerationProgress(stage);
      await Future<void>.delayed(const Duration(milliseconds: 350));
    }
  }

  @override
  Future<TodayPlan> today() => _guard(() async {
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final tomorrowEnd = todayStart.add(const Duration(days: 2));
    final (schedRes, goalsRes) = await (
      _api.get<Map<String, dynamic>>(
        '/schedule',
        queryParameters: {'start': todayStart.toUtc().toIso8601String(), 'end': tomorrowEnd.toUtc().toIso8601String()},
      ),
      _api.get<Map<String, dynamic>>('/goals', queryParameters: {'limit': 100}),
    ).wait;

    final days = _buildDays(
      todayStart,
      2,
      schedRes.data!,
      markCurrentNow: now,
    );
    return TodayPlan(
      today: days[0],
      tomorrow: days[1],
    );
  });

  @override
  Future<WeekPlan> week(DateTime weekStart) => _guard(() async {
    final mon = startOfWeek(weekStart);
    final end = mon.add(const Duration(days: 7));
    final (schedRes, goalsRes) = await (
      _api.get<Map<String, dynamic>>(
        '/schedule',
        queryParameters: {'start': mon.toUtc().toIso8601String(), 'end': end.toUtc().toIso8601String()},
      ),
      _api.get<Map<String, dynamic>>('/goals', queryParameters: {'limit': 100}),
    ).wait;

    final goals = [for (final g in (goalsRes.data!['items'] as List).cast<Map<String, dynamic>>()) goalFromApi(g)];
    final activeGoals = goals.where((g) => g.status == GoalStatus.active).length;
    final days = _buildDays(mon, 7, schedRes.data!, markCurrentNow: DateTime.now());
    final primaryGoal = goals.firstOrNull;
    final latestRun = schedRes.data!['latest_run'] as Map<String, dynamic>?;
    final warnings = (latestRun?['warnings'] as List?)?.cast<Map<String, dynamic>>() ?? const [];

    return WeekPlan(
      days: days,
      activeGoals: activeGoals,
      change: warnings.isNotEmpty ? warnings.first['message'] as String? : null,
      roadmapTitle: primaryGoal?.title,
      roadmapMeta: primaryGoal?.targetLabel,
      updatedJustNow: latestRun != null,
    );
  });

  @override
  Future<void> setBlockLocked(String blockId, {required bool locked}) =>
      _guard(() => _api.post<void>('/schedule/blocks/$blockId/${locked ? 'lock' : 'unlock'}'));

  @override
  Future<void> generateWeek(DateTime weekStart) => _guard(() async {
    final mon = startOfWeek(weekStart);
    final end = mon.add(const Duration(days: 7));
    await _api.post<void>(
      '/schedule/generate',
      options: Options(headers: {'Idempotency-Key': _idempotencyKey()}),
      data: {'start': mon.toUtc().toIso8601String(), 'end': end.toUtc().toIso8601String(), 'reason': 'manual'},
    );
  });

  static List<DayPlan> _buildDays(
    DateTime firstDay,
    int count,
    Map<String, dynamic> sched, {
    required DateTime markCurrentNow,
  }) {
    final items = (sched['items'] as List).cast<Map<String, dynamic>>();
    final fixed = (sched['fixed_occurrences'] as List? ?? const []).cast<Map<String, dynamic>>();
    final blocksByDay = <DateTime, List<ScheduleBlock>>{};

    for (final raw in items) {
      final start = DateTime.parse(raw['start_at'] as String).toLocal();
      final end = DateTime.parse(raw['end_at'] as String).toLocal();
      final dayKey = DateTime(start.year, start.month, start.day);
      final rawStatus = raw['status'] as String? ?? 'planned';
      final isActiveNow =
          rawStatus == 'planned' && !markCurrentNow.isBefore(start) && markCurrentNow.isBefore(end);
      final status = switch (rawStatus) {
        'completed' => BlockStatus.completed,
        _ when isActiveNow => BlockStatus.current,
        _ => BlockStatus.upcoming,
      };
      final kind = switch (raw['kind'] as String?) {
        'fixed' => BlockKind.fixed,
        'buffer' => BlockKind.buffer,
        _ => BlockKind.session,
      };
      blocksByDay
          .putIfAbsent(dayKey, () => [])
          .add(
            ScheduleBlock(
              id: raw['id'] as String,
              taskId: raw['task_id'] as String?,
              title: raw['title'] as String,
              kind: kind,
              start: start,
              end: end,
              context: raw['explain_reason'] as String?,
              status: status,
              isLocked: raw['is_locked'] as bool? ?? false,
            ),
          );
    }

    for (final occ in fixed) {
      final start = DateTime.parse(occ['start_at'] as String).toLocal();
      final end = DateTime.parse(occ['end_at'] as String).toLocal();
      final dayKey = DateTime(start.year, start.month, start.day);
      blocksByDay
          .putIfAbsent(dayKey, () => [])
          .add(
            ScheduleBlock(
              id: occ['event_id'] as String?,
              title: occ['title'] as String,
              kind: BlockKind.fixed,
              start: start,
              end: end,
              context: 'Fixed commitment',
            ),
          );
    }

    return [
      for (var i = 0; i < count; i++)
        (() {
          final day = DateTime(firstDay.year, firstDay.month, firstDay.day).add(Duration(days: i));
          final dayBlocks = [...?blocksByDay[day]]..sort((a, b) => a.start.compareTo(b.start));
          // Promote first upcoming session today as current if none started yet so S12 shows a clear NOW card.
          final isToday =
              day.year == markCurrentNow.year && day.month == markCurrentNow.month && day.day == markCurrentNow.day;
          if (isToday && !dayBlocks.any((b) => b.status == BlockStatus.current)) {
            final idx = dayBlocks.indexWhere((b) => b.kind == BlockKind.session && b.status == BlockStatus.upcoming);
            if (idx >= 0) {
              final b = dayBlocks[idx];
              dayBlocks[idx] = ScheduleBlock(
                id: b.id,
                taskId: b.taskId,
                title: b.title,
                kind: b.kind,
                start: b.start,
                end: b.end,
                context: b.context,
                status: BlockStatus.current,
                isLocked: b.isLocked,
              );
            }
          }
          return DayPlan(date: day, blocks: dayBlocks);
        })(),
    ];
  }

  static GenerationStage _stageFromName(String? name) => switch (name) {
    'schedule' => GenerationStage.schedule,
    'roadmap' => GenerationStage.roadmap,
    'time' => GenerationStage.time,
    'plan' => GenerationStage.plan,
    _ => GenerationStage.goals,
  };

  Future<T> _guard<T>(Future<T> Function() request) async {
    try {
      return await request();
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  static final _rand = Random.secure();
  static String _idempotencyKey() =>
      'k-${DateTime.now().microsecondsSinceEpoch}-${_rand.nextInt(1 << 20).toRadixString(16)}';
}
