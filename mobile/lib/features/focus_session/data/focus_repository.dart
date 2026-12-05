import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/networking/api_client.dart';
import '../domain/focus_models.dart';

abstract interface class FocusRepository {
  Future<FocusSessionRecord> startSession({required String taskId, int? plannedMinutes, String? note});
  Future<FocusSessionRecord?> getSession(String sessionId);
  Future<FocusSessionRecord> pauseSession(String sessionId);
  Future<FocusSessionRecord> resumeSession(String sessionId);
  Future<FocusFinishResult> finishSession(String sessionId, {int? actualMinutes, String? note});
  Future<FocusSessionRecord> updateNote(String sessionId, String note);
}

final focusRepositoryProvider = Provider<FocusRepository>((ref) => ApiFocusRepository(ref.watch(apiClientProvider)));

FocusSessionRecord focusSessionFromApi(Map<String, dynamic> json) => FocusSessionRecord(
  id: json['id'] as String,
  taskId: json['task_id'] as String?,
  status: json['status'] as String? ?? 'active',
  startedAt: DateTime.parse(json['started_at'] as String),
  pausedAt: json['paused_at'] == null ? null : DateTime.parse(json['paused_at'] as String),
  pausedTotalSeconds: json['paused_total_seconds'] as int? ?? 0,
  finishedAt: json['finished_at'] == null ? null : DateTime.parse(json['finished_at'] as String),
  plannedMinutes: json['planned_minutes'] as int? ?? 45,
  actualMinutes: json['actual_minutes'] as int?,
  note: json['note'] as String?,
);

class ApiFocusRepository implements FocusRepository {
  ApiFocusRepository(this._api);

  final Dio _api;

  @override
  Future<FocusSessionRecord> startSession({required String taskId, int? plannedMinutes, String? note}) =>
      _guard(() async {
        final res = await _api.post<Map<String, dynamic>>(
          '/focus-sessions',
          data: {'task_id': taskId, 'planned_minutes': ?plannedMinutes, 'note': ?note},
        );
        return focusSessionFromApi(res.data!);
      });

  @override
  Future<FocusSessionRecord?> getSession(String sessionId) => _guard(() async {
    try {
      final res = await _api.get<Map<String, dynamic>>('/focus-sessions/$sessionId');
      return focusSessionFromApi(res.data!);
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) return null;
      rethrow;
    }
  });

  @override
  Future<FocusSessionRecord> pauseSession(String sessionId) => _guard(() async {
    final res = await _api.post<Map<String, dynamic>>('/focus-sessions/$sessionId/pause');
    return focusSessionFromApi(res.data!);
  });

  @override
  Future<FocusSessionRecord> resumeSession(String sessionId) => _guard(() async {
    final res = await _api.post<Map<String, dynamic>>('/focus-sessions/$sessionId/resume');
    return focusSessionFromApi(res.data!);
  });

  @override
  Future<FocusFinishResult> finishSession(String sessionId, {int? actualMinutes, String? note}) => _guard(() async {
    final res = await _api.post<Map<String, dynamic>>(
      '/focus-sessions/$sessionId/finish',
      data: {'actual_minutes': ?actualMinutes, 'note': ?note},
    );
    final data = res.data!;
    final session = focusSessionFromApi(data['session'] as Map<String, dynamic>);
    final progress = data['progress'] as Map<String, dynamic>;
    return FocusFinishResult(
      session: session,
      actualMinutes: progress['actual_minutes'] as int? ?? session.actualMinutes ?? 0,
      plannedMinutes: progress['planned_minutes'] as int? ?? session.plannedMinutes,
      remainingMinutes: progress['remaining_minutes'] as int? ?? 0,
    );
  });

  @override
  Future<FocusSessionRecord> updateNote(String sessionId, String note) => _guard(() async {
    final res = await _api.patch<Map<String, dynamic>>('/focus-sessions/$sessionId', data: {'note': note});
    return focusSessionFromApi(res.data!);
  });

  Future<T> _guard<T>(Future<T> Function() request) async {
    try {
      return await request();
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }
}
