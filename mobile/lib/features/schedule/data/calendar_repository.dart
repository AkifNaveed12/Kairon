import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_timezone/flutter_timezone.dart';

import '../../../core/networking/api_client.dart';
import '../../goals/data/goals_repository.dart';
import '../../plan/data/plan_repository.dart';
import '../../tasks/data/task_repository.dart';

/// A fixed commitment (class, work shift…): a `calendar_events` row the scheduler plans around.
@immutable
class Commitment {
  const Commitment({required this.id, required this.title, required this.startAt, required this.endAt, this.weekdays});

  factory Commitment.fromJson(Map<String, dynamic> json) => Commitment(
    id: json['id'] as String,
    title: json['title'] as String,
    startAt: DateTime.parse(json['start_at'] as String).toLocal(),
    endAt: DateTime.parse(json['end_at'] as String).toLocal(),
    weekdays: (json['recurrence_weekdays'] as List?)?.cast<int>(),
  );

  final String id;
  final String title;
  final DateTime startAt;
  final DateTime endAt;

  /// ISO weekdays (1 = Monday … 7 = Sunday, same as [DateTime.weekday]); null = happens once.
  final List<int>? weekdays;
}

abstract interface class CalendarRepository {
  Future<List<Commitment>> list();
  Future<Commitment> create({
    required String title,
    required DateTime startAt,
    required DateTime endAt,
    List<int>? weekdays,
  });
  Future<Commitment> update(
    String id, {
    required String title,
    required DateTime startAt,
    required DateTime endAt,
    List<int>? weekdays,
  });
  Future<void> delete(String id);
}

final calendarRepositoryProvider = Provider<CalendarRepository>(
  (ref) => ApiCalendarRepository(ref.watch(apiClientProvider)),
);

final commitmentsProvider = FutureProvider.autoDispose<List<Commitment>>(
  (ref) => ref.watch(calendarRepositoryProvider).list(),
);

/// After any change to fixed times: the server has already re-planned around it, so every screen reloads.
void refreshAfterScheduleChange(WidgetRef ref) => ref
  ..invalidate(commitmentsProvider)
  ..invalidate(todayPlanProvider)
  ..invalidate(weekPlanProvider)
  ..invalidate(scheduleChangesProvider)
  ..invalidate(tasksProvider)
  ..invalidate(goalsProvider);

/// Device IANA timezone ("Asia/Karachi"); recurrence and free time are computed in it server-side.
/// Null when the platform can't tell — the API then falls back to the profile timezone.
Future<String?> deviceTimezone() async {
  try {
    return (await FlutterTimezone.getLocalTimezone()).identifier;
  } catch (_) {
    return null; // MissingPluginException in tests, ArgumentError on odd platforms
  }
}

class ApiCalendarRepository implements CalendarRepository {
  ApiCalendarRepository(this._api);

  final Dio _api;

  @override
  Future<List<Commitment>> list() => _guard(() async {
    // shortcut: first 100 only — onboarding users have a handful; page when a commitments screen exists.
    final r = await _api.get<Map<String, dynamic>>('/calendar/events', queryParameters: {'fixed': true, 'limit': 100});
    return [for (final e in r.data!['items'] as List) Commitment.fromJson(e as Map<String, dynamic>)];
  });

  @override
  Future<Commitment> create({
    required String title,
    required DateTime startAt,
    required DateTime endAt,
    List<int>? weekdays,
  }) => _guard(() async {
    final r = await _api.post<Map<String, dynamic>>(
      '/calendar/events',
      data: {
        'title': title,
        'start_at': _iso(startAt),
        'end_at': _iso(endAt),
        'timezone': await deviceTimezone(),
        'recurrence_weekdays': ?weekdays,
      },
    );
    return Commitment.fromJson(r.data!);
  });

  @override
  Future<Commitment> update(
    String id, {
    required String title,
    required DateTime startAt,
    required DateTime endAt,
    List<int>? weekdays,
  }) => _guard(() async {
    final r = await _api.patch<Map<String, dynamic>>(
      '/calendar/events/$id',
      data: {
        'title': title,
        'start_at': _iso(startAt),
        'end_at': _iso(endAt),
        'timezone': await deviceTimezone(),
        'recurrence_weekdays': weekdays, // null turns a weekly commitment into a one-time one
      },
    );
    return Commitment.fromJson(r.data!);
  });

  @override
  Future<void> delete(String id) => _guard(() => _api.delete<void>('/calendar/events/$id'));

  static String _iso(DateTime local) => local.toUtc().toIso8601String();

  Future<T> _guard<T>(Future<T> Function() request) async {
    try {
      return await request();
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }
}
