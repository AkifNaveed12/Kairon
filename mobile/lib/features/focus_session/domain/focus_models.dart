import 'package:flutter/foundation.dart';

@immutable
class FocusSessionRecord {
  const FocusSessionRecord({
    required this.id,
    required this.taskId,
    required this.status,
    required this.startedAt,
    required this.plannedMinutes,
    this.pausedAt,
    this.pausedTotalSeconds = 0,
    this.finishedAt,
    this.actualMinutes,
    this.note,
  });

  final String id;
  final String? taskId;
  final String status;
  final DateTime startedAt;
  final DateTime? pausedAt;
  final int pausedTotalSeconds;
  final DateTime? finishedAt;
  final int plannedMinutes;
  final int? actualMinutes;
  final String? note;

  Duration get plannedDuration => Duration(minutes: plannedMinutes);
  bool get isPaused => status == 'paused';
  bool get isFinished => status == 'finished';

  FocusSessionRecord copyWith({
    String? status,
    DateTime? pausedAt,
    int? pausedTotalSeconds,
    DateTime? finishedAt,
    int? actualMinutes,
    String? note,
  }) => FocusSessionRecord(
    id: id,
    taskId: taskId,
    status: status ?? this.status,
    startedAt: startedAt,
    pausedAt: pausedAt ?? this.pausedAt,
    pausedTotalSeconds: pausedTotalSeconds ?? this.pausedTotalSeconds,
    finishedAt: finishedAt ?? this.finishedAt,
    plannedMinutes: plannedMinutes,
    actualMinutes: actualMinutes ?? this.actualMinutes,
    note: note ?? this.note,
  );
}

@immutable
class FocusFinishResult {
  const FocusFinishResult({
    required this.session,
    required this.actualMinutes,
    required this.plannedMinutes,
    required this.remainingMinutes,
  });

  final FocusSessionRecord session;
  final int actualMinutes;
  final int plannedMinutes;
  final int remainingMinutes;
}
