import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../goals/data/goals_repository.dart';
import '../../../goals/data/weekly_targets_repository.dart';
import '../../../tasks/data/task_repository.dart';
import '../../data/focus_repository.dart';
import '../../domain/focus_models.dart';
import '../../domain/focus_timer.dart';

@immutable
class FocusSessionState {
  const FocusSessionState({required this.session, required this.timer});

  final FocusSessionRecord session;
  final FocusSessionTimer timer;

  FocusSessionState copyWith({FocusSessionRecord? session, FocusSessionTimer? timer}) => FocusSessionState(
    session: session ?? this.session,
    timer: timer ?? this.timer,
  );
}

final focusSessionProvider =
    AsyncNotifierProvider.family.autoDispose<FocusSessionNotifier, FocusSessionState?, String>(
      FocusSessionNotifier.new,
    );

class FocusSessionNotifier extends AsyncNotifier<FocusSessionState?> {
  FocusSessionNotifier(this.sessionId);

  final String sessionId;
  Timer? _ticker;

  FocusRepository get _repo => ref.read(focusRepositoryProvider);

  @override
  Future<FocusSessionState?> build() async {
    ref.onDispose(() => _ticker?.cancel());
    final session = await ref.watch(focusRepositoryProvider).getSession(sessionId);
    if (session == null) return null;
    final timer = _timerFromRecord(session);
    _syncTicker(timer.isRunning);
    return FocusSessionState(session: session, timer: timer);
  }

  static FocusSessionTimer _timerFromRecord(FocusSessionRecord s) {
    final baseElapsed = DateTime.now().difference(s.startedAt) - Duration(seconds: s.pausedTotalSeconds);
    if (s.isPaused || s.isFinished) {
      final frozenEnd = s.pausedAt ?? s.finishedAt ?? DateTime.now();
      final frozen = frozenEnd.difference(s.startedAt) - Duration(seconds: s.pausedTotalSeconds);
      return FocusSessionTimer(
        plannedDuration: s.plannedDuration,
        accumulated: frozen.isNegative ? Duration.zero : frozen,
      );
    }
    return FocusSessionTimer(
      plannedDuration: s.plannedDuration,
      accumulated: Duration.zero,
      startedAt: DateTime.now().subtract(baseElapsed.isNegative ? Duration.zero : baseElapsed),
    );
  }

  void _syncTicker(bool running) {
    _ticker?.cancel();
    if (!running) return;
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      final current = state.value;
      if (current != null && current.timer.isRunning) {
        state = AsyncData(
          current.copyWith(
            timer: FocusSessionTimer(
              plannedDuration: current.timer.plannedDuration,
              accumulated: current.timer.accumulated,
              startedAt: current.timer.startedAt,
            ),
          ),
        );
      }
    });
  }

  Future<void> togglePause() async {
    final current = state.value;
    if (current == null) return;
    final now = DateTime.now();
    final updated = current.timer.isRunning
        ? await _repo.pauseSession(current.session.id)
        : await _repo.resumeSession(current.session.id);
    final nextTimer = current.timer.isRunning ? current.timer.pause(now) : current.timer.resume(now);
    _syncTicker(nextTimer.isRunning);
    state = AsyncData(FocusSessionState(session: updated, timer: nextTimer));
  }

  Future<void> saveNote(String note) async {
    final current = state.value;
    if (current == null) return;
    final updated = await _repo.updateNote(current.session.id, note.trim());
    state = AsyncData(current.copyWith(session: updated));
    if (updated.taskId != null) {
      ref.invalidate(taskDetailProvider(updated.taskId!));
      ref.invalidate(tasksProvider);
    }
  }

  Future<FocusFinishResult> finish({int? actualMinutes}) async {
    final current = state.value;
    if (current == null) throw StateError('No active session loaded.');
    final minutes = actualMinutes ?? current.timer.elapsed(DateTime.now()).inMinutes;
    final result = await _repo.finishSession(current.session.id, actualMinutes: minutes, note: current.session.note);
    _ticker?.cancel();
    state = AsyncData(
      current.copyWith(
        session: result.session,
        timer: current.timer.pause(DateTime.now()),
      ),
    );
    if (result.session.taskId != null) {
      ref.invalidate(taskDetailProvider(result.session.taskId!));
    }
    ref
      ..invalidate(tasksProvider)
      ..invalidate(goalsProvider)
      ..invalidate(weeklyTargetsProvider);
    return result;
  }
}

final focusTimerProvider = NotifierProvider.family.autoDispose<FocusTimerNotifier, FocusSessionTimer, Duration>(
  FocusTimerNotifier.new,
);

class FocusTimerNotifier extends Notifier<FocusSessionTimer> {
  FocusTimerNotifier(this.plannedDuration);

  final Duration plannedDuration;
  Timer? _ticker;

  @override
  FocusSessionTimer build() {
    final now = DateTime.now();
    _startTicker();
    ref.onDispose(() => _ticker?.cancel());
    return FocusSessionTimer.start(plannedDuration: plannedDuration, now: now);
  }

  void _startTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (state.isRunning) {
        state = FocusSessionTimer(
          plannedDuration: state.plannedDuration,
          accumulated: state.accumulated,
          startedAt: state.startedAt,
        );
      }
    });
  }

  void togglePause() {
    final now = DateTime.now();
    state = state.isRunning ? state.pause(now) : state.resume(now);
  }

  void pause() {
    state = state.pause(DateTime.now());
  }
}
