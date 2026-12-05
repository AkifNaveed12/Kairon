import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/networking/api_client.dart';

@immutable
class DailyMetric {
  const DailyMetric({
    required this.date,
    required this.plannedMinutes,
    required this.actualMinutes,
    required this.availableMinutes,
    required this.completedSessions,
    required this.missedSessions,
    required this.rescheduledSessions,
  });

  factory DailyMetric.fromJson(Map<String, dynamic> json) => DailyMetric(
    date: DateTime.parse(json['metric_date'] as String),
    plannedMinutes: (json['planned_minutes'] as num?)?.toInt() ?? 0,
    actualMinutes: (json['actual_minutes'] as num?)?.toInt() ?? 0,
    availableMinutes: (json['available_minutes'] as num?)?.toInt() ?? 0,
    completedSessions: (json['completed_sessions'] as num?)?.toInt() ?? 0,
    missedSessions: (json['missed_sessions'] as num?)?.toInt() ?? 0,
    rescheduledSessions: (json['rescheduled_sessions'] as num?)?.toInt() ?? 0,
  );

  final DateTime date;
  final int plannedMinutes;
  final int actualMinutes;
  final int availableMinutes;
  final int completedSessions;
  final int missedSessions;
  final int rescheduledSessions;
}

@immutable
class GoalProgressMetric {
  const GoalProgressMetric({
    required this.goalId,
    required this.title,
    required this.status,
    required this.completedTasks,
    required this.totalTasks,
    required this.completionRate,
  });

  factory GoalProgressMetric.fromJson(Map<String, dynamic> json) => GoalProgressMetric(
    goalId: json['goal_id'] as String,
    title: json['title'] as String,
    status: json['status'] as String,
    completedTasks: (json['completed_tasks'] as num?)?.toInt() ?? 0,
    totalTasks: (json['total_tasks'] as num?)?.toInt() ?? 0,
    completionRate: (json['completion_rate'] as num?)?.toDouble() ?? 0.0,
  );

  final String goalId;
  final String title;
  final String status;
  final int completedTasks;
  final int totalTasks;
  final double completionRate;
}

@immutable
class AnalyticsOverview {
  const AnalyticsOverview({
    required this.plannedMinutes,
    required this.actualMinutes,
    required this.availableMinutes,
    required this.completionRate,
    required this.scheduleAdherence,
    required this.utilizationRate,
    required this.completedSessions,
    required this.missedSessions,
    required this.rescheduledSessions,
    this.trendPercent,
    this.daily = const [],
    this.goals = const [],
  });

  factory AnalyticsOverview.fromJson(Map<String, dynamic> json) => AnalyticsOverview(
    plannedMinutes: (json['planned_minutes'] as num?)?.toInt() ?? 0,
    actualMinutes: (json['actual_minutes'] as num?)?.toInt() ?? 0,
    availableMinutes: (json['available_minutes'] as num?)?.toInt() ?? 0,
    completionRate: (json['completion_rate'] as num?)?.toDouble() ?? 0.0,
    scheduleAdherence: (json['schedule_adherence'] as num?)?.toDouble() ?? 0.0,
    utilizationRate: (json['utilization_rate'] as num?)?.toDouble() ?? 0.0,
    completedSessions: (json['completed_sessions'] as num?)?.toInt() ?? 0,
    missedSessions: (json['missed_sessions'] as num?)?.toInt() ?? 0,
    rescheduledSessions: (json['rescheduled_sessions'] as num?)?.toInt() ?? 0,
    trendPercent: (json['actual_minutes_trend_percent'] as num?)?.toDouble(),
    daily: [for (final d in (json['daily'] as List? ?? const []).cast<Map<String, dynamic>>()) DailyMetric.fromJson(d)],
    goals: [
      for (final g in (json['goals'] as List? ?? const []).cast<Map<String, dynamic>>()) GoalProgressMetric.fromJson(g),
    ],
  );

  final int plannedMinutes;
  final int actualMinutes;
  final int availableMinutes;
  final double completionRate;
  final double scheduleAdherence;
  final double utilizationRate;
  final int completedSessions;
  final int missedSessions;
  final int rescheduledSessions;
  final double? trendPercent;
  final List<DailyMetric> daily;
  final List<GoalProgressMetric> goals;
}

abstract interface class AnalyticsRepository {
  Future<AnalyticsOverview> fetchOverview({int days = 7});
  Future<void> refresh();
}

final analyticsRepositoryProvider = Provider<AnalyticsRepository>(
  (ref) => ApiAnalyticsRepository(ref.watch(apiClientProvider)),
);

final analyticsOverviewProvider = FutureProvider.autoDispose.family<AnalyticsOverview, int>(
  (ref, days) => ref.watch(analyticsRepositoryProvider).fetchOverview(days: days),
);

class ApiAnalyticsRepository implements AnalyticsRepository {
  ApiAnalyticsRepository(this._api);

  final Dio _api;

  @override
  Future<AnalyticsOverview> fetchOverview({int days = 7}) async {
    try {
      final res = await _api.get<Map<String, dynamic>>('/analytics/overview', queryParameters: {'days': days});
      return AnalyticsOverview.fromJson(res.data!);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  @override
  Future<void> refresh() async {
    try {
      await _api.post<Map<String, dynamic>>('/analytics/refresh');
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }
}
