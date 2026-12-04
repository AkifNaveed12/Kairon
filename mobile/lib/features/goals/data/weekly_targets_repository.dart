import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/networking/api_client.dart';

/// What a weekly target counts (planning.md Phase 6). Steps = roadmap steps completed that week.
enum TargetMetric {
  items('Steps', 'steps'),
  minutes('Minutes', 'min'),
  sessions('Sessions', 'sessions');

  const TargetMetric(this.label, this.unit);
  final String label;
  final String unit;
}

/// A goal's target for one week; progress is computed server-side from completed work.
@immutable
class WeeklyTarget {
  const WeeklyTarget({
    required this.id,
    required this.goalId,
    required this.weekStart,
    required this.metric,
    required this.targetValue,
    required this.completedValue,
    required this.percent,
    required this.version,
  });

  factory WeeklyTarget.fromJson(Map<String, dynamic> json) => WeeklyTarget(
    id: json['id'] as String,
    goalId: json['goal_id'] as String,
    weekStart: DateTime.parse(json['week_start'] as String),
    metric: TargetMetric.values.byName(json['metric'] as String),
    targetValue: json['target_value'] as int,
    completedValue: json['completed_value'] as int,
    percent: json['progress_percent'] as int,
    version: json['version'] as int,
  );

  final String id;
  final String goalId;
  final DateTime weekStart;
  final TargetMetric metric;
  final int targetValue;
  final int completedValue;
  final int percent;
  final int version;

  /// "1 of 3 steps" — the pacing line on S15 and S21.
  String get summary => '$completedValue of $targetValue ${metric.unit}';
}

abstract interface class WeeklyTargetsRepository {
  Future<List<WeeklyTarget>> list(DateTime weekStart);
  Future<void> create({
    required String goalId,
    required DateTime weekStart,
    required TargetMetric metric,
    required int value,
  });
  Future<void> update(WeeklyTarget target, int value);
  Future<void> delete(String id);
}

final weeklyTargetsRepositoryProvider = Provider<WeeklyTargetsRepository>(
  (ref) => ApiWeeklyTargetsRepository(ref.watch(apiClientProvider)),
);

/// Targets for the week starting on the given local Monday.
final weeklyTargetsProvider = FutureProvider.autoDispose.family<List<WeeklyTarget>, DateTime>(
  (ref, weekStart) => ref.watch(weeklyTargetsRepositoryProvider).list(weekStart),
);

class ApiWeeklyTargetsRepository implements WeeklyTargetsRepository {
  ApiWeeklyTargetsRepository(this._api);

  final Dio _api;
  static final _day = DateFormat('yyyy-MM-dd');

  @override
  Future<List<WeeklyTarget>> list(DateTime weekStart) => _guard(() async {
    final r = await _api.get<Map<String, dynamic>>(
      '/weekly-targets',
      queryParameters: {'week_start': _day.format(weekStart), 'limit': 100},
    );
    return [for (final t in r.data!['items'] as List) WeeklyTarget.fromJson(t as Map<String, dynamic>)];
  });

  @override
  Future<void> create({
    required String goalId,
    required DateTime weekStart,
    required TargetMetric metric,
    required int value,
  }) => _guard(
    () => _api.post<void>(
      '/weekly-targets',
      data: {'goal_id': goalId, 'week_start': _day.format(weekStart), 'metric': metric.name, 'target_value': value},
    ),
  );

  @override
  Future<void> update(WeeklyTarget target, int value) => _guard(
    () => _api.patch<void>('/weekly-targets/${target.id}', data: {'target_value': value, 'version': target.version}),
  );

  @override
  Future<void> delete(String id) => _guard(() => _api.delete<void>('/weekly-targets/$id'));

  Future<T> _guard<T>(Future<T> Function() request) async {
    try {
      return await request();
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }
}
