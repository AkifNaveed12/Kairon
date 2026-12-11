import 'dart:async';
import 'dart:math';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utilities/cache_for.dart';
import '../../../core/networking/api_client.dart';
import '../../../core/sync/sync_controller.dart';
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
  Future<List<ScheduleChangeItem>> changes({DateTime? since, int limit = 20});
  Future<void> setBlockLocked(String blockId, {required bool locked, int? version, int? planningVersion});
  Future<void> moveBlock(
    String blockId, {
    required DateTime start,
    required DateTime end,
    int? version,
    int? planningVersion,
  });
  Future<void> completeBlock(String blockId, {int? actualMinutes, int? version, int? planningVersion});
  Future<void> partialBlock(String blockId, {required int actualMinutes, int? version, int? planningVersion});
  Future<void> missBlock(String blockId, {String? reason, int? version, int? planningVersion});
  Future<void> generateWeek(DateTime weekStart);
  Future<void> reschedule({
    DateTime? start,
    DateTime? end,
    String reason = 'manual',
    String? taskId,
    int? planningVersion,
  });

  /// Marks sessions that ended without being done as missed and replans; returns how many were missed.
  Future<int> catchUp();
}

final planRepositoryProvider = Provider<PlanRepository>(
  (ref) => ApiPlanRepository(ref.watch(apiClientProvider), ref.read(syncControllerProvider.notifier)),
);

const _tabCache = Duration(minutes: 3);
final todayPlanProvider = FutureProvider.autoDispose<TodayPlan>((ref) {
  ref.cacheFor(_tabCache);
  ref.watch(syncControllerProvider.select((s) => s.syncRevision));
  return ref.watch(planRepositoryProvider).today();
});
final weekPlanProvider = FutureProvider.family.autoDispose<WeekPlan, DateTime>((ref, weekStart) {
  ref.cacheFor(_tabCache);
  ref.watch(syncControllerProvider.select((s) => s.syncRevision));
  return ref.watch(planRepositoryProvider).week(weekStart);
});
final scheduleChangesProvider = FutureProvider.autoDispose<List<ScheduleChangeItem>>((ref) {
  ref.cacheFor(_tabCache);
  ref.watch(syncControllerProvider.select((s) => s.syncRevision));
  return ref.watch(planRepositoryProvider).changes();
});

class ApiPlanRepository implements PlanRepository {
  ApiPlanRepository(this._api, [this._sync]);

  final Dio _api;
  final SyncController? _sync;

  static const _todayCacheKey = 'today_plan';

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
                  'weekly_target_minutes': ?g.weeklyTargetMinutes,
                },
          ],
        },
      ),
    );

    final jobId = res.data!['job_id'] as String;
    yield const GenerationProgress(GenerationStage.goals);

    for (var attempt = 0; attempt < 180; attempt++) {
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
    throw const ApiException('POLL_TIMEOUT', 'Plan generation timed out. Check your plan shortly.');
  }

  @override
  Future<TodayPlan> today() async {
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final tomorrowEnd = todayStart.add(const Duration(days: 2));
    try {
      final responses = await Future.wait<Response<Map<String, dynamic>>>([
        _api.get<Map<String, dynamic>>(
          '/schedule',
          queryParameters: {'start': todayStart.toUtc().toIso8601String(), 'end': tomorrowEnd.toUtc().toIso8601String()},
        ),
        _api.get<Map<String, dynamic>>('/schedule/changes', queryParameters: {'limit': 15}),
      ]);
      final schedRes = responses[0];
      final changesRes = responses[1];

      final schedData = schedRes.data!;
      final changesData = changesRes.data!;
      final syncedAt = schedData['synced_at'] != null
          ? DateTime.parse(schedData['synced_at'] as String).toUtc()
          : DateTime.now().toUtc();
      await _sync?.writeCache(
        _todayCacheKey,
        {'sched': schedData, 'changes': changesData},
        serverSyncedAt: syncedAt,
      );
      _sync?.recordOnlineSuccess(serverSyncedAt: syncedAt);
      return _todayFromRaw(todayStart, now, schedData, changesData);
    } on DioException catch (dioErr) {
      if (isNetworkDioError(dioErr)) {
        _sync?.recordNetworkFailure();
        final cached = await _sync?.readCache(_todayCacheKey);
        if (cached != null) {
          return _todayFromRaw(
            todayStart,
            now,
            Map<String, dynamic>.from(cached.payload['sched'] as Map),
            Map<String, dynamic>.from(cached.payload['changes'] as Map),
          );
        }
      }
      throw ApiException.fromDio(dioErr);
    }
  }

  static TodayPlan _todayFromRaw(
    DateTime todayStart,
    DateTime now,
    Map<String, dynamic> sched,
    Map<String, dynamic> changes,
  ) {
    final parsedChanges = _parseChanges(changes);
    final adaptiveChanges = parsedChanges.where((c) => c.action != 'created').toList();
    final highlightChanges = adaptiveChanges.isNotEmpty ? adaptiveChanges : parsedChanges;
    final movedBlockIds = {
      for (final c in parsedChanges)
        if ((c.action == 'moved' || c.action == 'resized') && c.blockId != null) c.blockId!,
    };
    final latestRun = sched['latest_run'] as Map<String, dynamic>?;
    final warnings = (latestRun?['warnings'] as List?)?.cast<Map<String, dynamic>>() ?? const [];

    final days = _buildDays(todayStart, 2, sched, markCurrentNow: now, movedBlockIds: movedBlockIds);
    final leadReason = highlightChanges.isNotEmpty
        ? highlightChanges.first.reason
        : (warnings.isNotEmpty ? warnings.first['message'] as String? : null);

    return TodayPlan(
      today: days[0],
      tomorrow: days[1],
      change: leadReason,
      adaptiveHeadline: highlightChanges.isNotEmpty ? 'Plan adapted to keep your week realistic' : null,
      adaptiveBody: highlightChanges.isNotEmpty ? highlightChanges.first.reason : null,
      adjustments: [
        for (final c in highlightChanges.take(5))
          AdaptiveAdjustment(
            title: c.taskTitle ?? 'Scheduled session',
            detail: c.reason,
            durationLabel: c.duration != null ? formatDuration(c.duration!) : 'Updated',
          ),
      ],
      planningVersion: sched['planning_version'] as int?,
    );
  }

  @override
  Future<WeekPlan> week(DateTime weekStart) async {
    final mon = startOfWeek(weekStart);
    final end = mon.add(const Duration(days: 7));
    final weekKey = 'week_plan:${mon.toIso8601String().substring(0, 10)}';
    try {
      final responses = await Future.wait<Response<Map<String, dynamic>>>([
        _api.get<Map<String, dynamic>>(
          '/schedule',
          queryParameters: {'start': mon.toUtc().toIso8601String(), 'end': end.toUtc().toIso8601String()},
        ),
        _api.get<Map<String, dynamic>>('/goals', queryParameters: {'limit': 100}),
        _api.get<Map<String, dynamic>>('/schedule/changes', queryParameters: {'limit': 10}),
      ]);
      final schedRes = responses[0];
      final goalsRes = responses[1];
      final changesRes = responses[2];

      final schedData = schedRes.data!;
      final goalsData = goalsRes.data!;
      final changesData = changesRes.data!;
      final syncedAt = schedData['synced_at'] != null
          ? DateTime.parse(schedData['synced_at'] as String).toUtc()
          : DateTime.now().toUtc();
      await _sync?.writeCache(
        weekKey,
        {'sched': schedData, 'goals': goalsData, 'changes': changesData},
        serverSyncedAt: syncedAt,
      );
      _sync?.recordOnlineSuccess(serverSyncedAt: syncedAt);
      return _weekFromRaw(mon, schedData, goalsData, changesData);
    } on DioException catch (dioErr) {
      if (isNetworkDioError(dioErr)) {
        _sync?.recordNetworkFailure();
        final cached = await _sync?.readCache(weekKey);
        if (cached != null) {
          return _weekFromRaw(
            mon,
            Map<String, dynamic>.from(cached.payload['sched'] as Map),
            Map<String, dynamic>.from(cached.payload['goals'] as Map),
            Map<String, dynamic>.from(cached.payload['changes'] as Map),
          );
        }
      }
      throw ApiException.fromDio(dioErr);
    }
  }

  static WeekPlan _weekFromRaw(
    DateTime mon,
    Map<String, dynamic> sched,
    Map<String, dynamic> goalsBody,
    Map<String, dynamic> changesBody,
  ) {
    final goals = [for (final g in (goalsBody['items'] as List).cast<Map<String, dynamic>>()) goalFromApi(g)];
    final activeGoals = goals.where((g) => g.status == GoalStatus.active).length;
    final parsedChanges = _parseChanges(changesBody);
    final movedBlockIds = {
      for (final c in parsedChanges)
        if ((c.action == 'moved' || c.action == 'resized') && c.blockId != null) c.blockId!,
    };
    final days = _buildDays(mon, 7, sched, markCurrentNow: DateTime.now(), movedBlockIds: movedBlockIds);
    final primaryGoal = goals.firstOrNull;
    final latestRun = sched['latest_run'] as Map<String, dynamic>?;
    final warnings = (latestRun?['warnings'] as List?)?.cast<Map<String, dynamic>>() ?? const [];
    final nonCreate = parsedChanges.where((c) => c.action != 'created').firstOrNull;

    return WeekPlan(
      days: days,
      activeGoals: activeGoals,
      change: nonCreate?.reason ?? (warnings.isNotEmpty ? warnings.first['message'] as String? : null),
      roadmapTitle: primaryGoal?.title,
      roadmapMeta: primaryGoal?.targetLabel,
      primaryGoalId: primaryGoal?.id,
      updatedJustNow: latestRun != null || parsedChanges.isNotEmpty,
      planningVersion: sched['planning_version'] as int?,
    );
  }

  @override
  Future<List<ScheduleChangeItem>> changes({DateTime? since, int limit = 20}) => _guard(() async {
    final res = await _api.get<Map<String, dynamic>>(
      '/schedule/changes',
      queryParameters: {
        'since': ?since?.toUtc().toIso8601String(),
        'limit': limit,
      },
    );
    return _parseChanges(res.data!);
  });

  @override
  Future<void> setBlockLocked(String blockId, {required bool locked, int? version, int? planningVersion}) => _guard(
    () => _api.post<void>(
      '/schedule/blocks/$blockId/${locked ? 'lock' : 'unlock'}',
      data: {
        'version': ?version,
        'expected_planning_version': ?planningVersion,
      },
    ),
  );

  @override
  Future<void> moveBlock(
    String blockId, {
    required DateTime start,
    required DateTime end,
    int? version,
    int? planningVersion,
  }) => _guard(
    () => _api.patch<void>(
      '/schedule/blocks/$blockId',
      data: {
        'start_at': start.toUtc().toIso8601String(),
        'end_at': end.toUtc().toIso8601String(),
        'version': ?version,
        'expected_planning_version': ?planningVersion,
      },
    ),
  );

  @override
  Future<void> completeBlock(String blockId, {int? actualMinutes, int? version, int? planningVersion}) async {
    final key = _idempotencyKey();
    final body = {
      'actual_minutes': ?actualMinutes,
      'version': ?version,
      'expected_planning_version': ?planningVersion,
    };
    try {
      await _api.post<void>(
        '/schedule/blocks/$blockId/complete',
        options: Options(headers: {'Idempotency-Key': key, if (version != null) 'If-Match': '"$version"'}),
        data: body,
      );
      _sync?.recordOnlineSuccess();
    } on DioException catch (e) {
      if (isNetworkDioError(e) && _sync != null) {
        await _sync.enqueue(
          operation: 'block.complete',
          method: 'POST',
          path: '/schedule/blocks/$blockId/complete',
          body: body,
          entityVersion: version,
          planningVersion: planningVersion,
        );
        await _patchCachedScheduleBlockStatus(blockId, 'completed');
        return;
      }
      throw ApiException.fromDio(e);
    }
  }

  Future<void> _patchCachedScheduleBlockStatus(String blockId, String status) async {
    final sync = _sync;
    if (sync == null) return;
    final keys = [
      _todayCacheKey,
      'week_plan:${startOfWeek(DateTime.now()).toIso8601String().substring(0, 10)}',
    ];
    for (final key in keys) {
      final cached = await sync.readCache(key);
      if (cached == null) continue;
      final sched = Map<String, dynamic>.from(cached.payload['sched'] as Map);
      final items = [
        for (final raw in (sched['items'] as List? ?? const []).cast<Map<String, dynamic>>())
          if (raw['id'] == blockId) {...raw, 'status': status} else raw,
      ];
      sched['items'] = items;
      await sync.writeCache(
        key,
        {...cached.payload, 'sched': sched},
        serverSyncedAt: cached.serverSyncedAt,
        markOnline: false,
      );
    }
  }

  @override
  Future<void> partialBlock(
    String blockId, {
    required int actualMinutes,
    int? version,
    int? planningVersion,
  }) => _guard(
    () => _api.post<void>(
      '/schedule/blocks/$blockId/partial',
      data: {
        'actual_minutes': actualMinutes,
        'version': ?version,
        'expected_planning_version': ?planningVersion,
      },
    ),
  );

  @override
  Future<void> missBlock(String blockId, {String? reason, int? version, int? planningVersion}) => _guard(
    () => _api.post<void>(
      '/schedule/blocks/$blockId/miss',
      data: {
        'reason': ?reason,
        'version': ?version,
        'expected_planning_version': ?planningVersion,
      },
    ),
  );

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

  @override
  Future<void> reschedule({
    DateTime? start,
    DateTime? end,
    String reason = 'manual',
    String? taskId,
    int? planningVersion,
  }) => _guard(() async {
    await _api.post<void>(
      '/schedule/reschedule',
      options: Options(headers: {'Idempotency-Key': _idempotencyKey()}),
      data: {
        'start': ?start?.toUtc().toIso8601String(),
        'end': ?end?.toUtc().toIso8601String(),
        'reason': reason,
        'task_id': ?taskId,
        'expected_planning_version': ?planningVersion,
      },
    );
  });

  @override
  Future<int> catchUp() => _guard(() async {
    final res = await _api.post<Map<String, dynamic>>('/schedule/catch-up');
    return res.data!['missed_count'] as int;
  });

  static List<ScheduleChangeItem> _parseChanges(Map<String, dynamic> body) {
    final raw = (body['items'] as List? ?? const []).cast<Map<String, dynamic>>();
    return [
      for (final c in raw)
        ScheduleChangeItem(
          id: c['id'] as String,
          scheduleRunId: c['schedule_run_id'] as String,
          blockId: c['block_id'] as String?,
          taskId: c['task_id'] as String?,
          taskTitle: c['task_title'] as String?,
          action: c['action'] as String,
          beforeStart: c['before_start_at'] != null ? DateTime.parse(c['before_start_at'] as String).toLocal() : null,
          beforeEnd: c['before_end_at'] != null ? DateTime.parse(c['before_end_at'] as String).toLocal() : null,
          afterStart: c['after_start_at'] != null ? DateTime.parse(c['after_start_at'] as String).toLocal() : null,
          afterEnd: c['after_end_at'] != null ? DateTime.parse(c['after_end_at'] as String).toLocal() : null,
          reason: c['reason'] as String,
          createdAt: DateTime.parse(c['created_at'] as String).toLocal(),
        ),
    ];
  }

  static List<DayPlan> _buildDays(
    DateTime firstDay,
    int count,
    Map<String, dynamic> sched, {
    required DateTime markCurrentNow,
    Set<String> movedBlockIds = const {},
  }) {
    final items = (sched['items'] as List).cast<Map<String, dynamic>>();
    final fixed = (sched['fixed_occurrences'] as List? ?? const []).cast<Map<String, dynamic>>();
    final blocksByDay = <DateTime, List<ScheduleBlock>>{};

    for (final raw in items) {
      final blockId = raw['id'] as String;
      final start = DateTime.parse(raw['start_at'] as String).toLocal();
      final end = DateTime.parse(raw['end_at'] as String).toLocal();
      final dayKey = DateTime(start.year, start.month, start.day);
      final rawStatus = raw['status'] as String? ?? 'planned';
      final isActiveNow =
          rawStatus == 'planned' && !markCurrentNow.isBefore(start) && markCurrentNow.isBefore(end);
      final status = switch (rawStatus) {
        'completed' => BlockStatus.completed,
        'missed' => BlockStatus.missed,
        _ when isActiveNow => BlockStatus.current,
        _ => BlockStatus.upcoming,
      };
      final kind = switch (raw['kind'] as String?) {
        'fixed' => BlockKind.fixed,
        'buffer' => BlockKind.buffer,
        _ => BlockKind.session,
      };
      final tag = switch (rawStatus) {
        'missed' => 'Missed',
        'partially_completed' => 'Partial',
        _ => null,
      };
      final isRescheduled = movedBlockIds.contains(blockId);
      blocksByDay
          .putIfAbsent(dayKey, () => [])
          .add(
            ScheduleBlock(
              id: blockId,
              taskId: raw['task_id'] as String?,
              title: raw['title'] as String,
              kind: kind,
              start: start,
              end: end,
              context: raw['explain_reason'] as String?,
              tag: tag,
              status: status,
              isLocked: raw['is_locked'] as bool? ?? false,
              isRescheduled: isRescheduled,
              rescheduleNote: isRescheduled ? raw['explain_reason'] as String? : null,
              version: raw['version'] as int? ?? 1,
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
              context: switch (occ['source']) {
                'google' => 'Google Calendar',
                'import' => 'Imported timetable',
                _ => 'Fixed commitment',
              },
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
      if (isNetworkDioError(e)) _sync?.recordNetworkFailure();
      throw ApiException.fromDio(e);
    }
  }

  static final _rand = Random.secure();
  static String _idempotencyKey() =>
      'k-${DateTime.now().microsecondsSinceEpoch}-${_rand.nextInt(1 << 20).toRadixString(16)}';
}
