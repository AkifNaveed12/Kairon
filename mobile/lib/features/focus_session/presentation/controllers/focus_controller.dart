import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/focus_timer.dart';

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
        // Trigger listener rebuilds from wall-clock timestamps without mutating accumulated time.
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
