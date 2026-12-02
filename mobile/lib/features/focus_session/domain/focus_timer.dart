import 'package:flutter/foundation.dart';

/// Timestamp-backed focus timer (DESIGN.md §14 S18: survives backgrounding).
@immutable
class FocusSessionTimer {
  const FocusSessionTimer({
    required this.plannedDuration,
    this.accumulated = Duration.zero,
    this.startedAt,
  });

  factory FocusSessionTimer.start({required Duration plannedDuration, required DateTime now}) =>
      FocusSessionTimer(plannedDuration: plannedDuration, startedAt: now);

  final Duration plannedDuration;
  final Duration accumulated;
  final DateTime? startedAt;

  bool get isRunning => startedAt != null;

  Duration elapsed(DateTime now) {
    final running = startedAt == null ? Duration.zero : now.difference(startedAt!);
    final total = accumulated + (running.isNegative ? Duration.zero : running);
    return total.isNegative ? Duration.zero : total;
  }

  Duration remaining(DateTime now) {
    final left = plannedDuration - elapsed(now);
    return left.isNegative ? Duration.zero : left;
  }

  double remainingFraction(DateTime now) {
    if (plannedDuration.inMilliseconds <= 0) return 0;
    return (remaining(now).inMilliseconds / plannedDuration.inMilliseconds).clamp(0.0, 1.0);
  }

  double elapsedFraction(DateTime now) => (1.0 - remainingFraction(now)).clamp(0.0, 1.0);

  FocusSessionTimer pause(DateTime now) {
    if (!isRunning) return this;
    return FocusSessionTimer(plannedDuration: plannedDuration, accumulated: elapsed(now));
  }

  FocusSessionTimer resume(DateTime now) {
    if (isRunning) return this;
    return FocusSessionTimer(plannedDuration: plannedDuration, accumulated: accumulated, startedAt: now);
  }

  static String formatCountdown(Duration d) {
    final totalSeconds = d.inSeconds;
    final mins = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final secs = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  static String formatElapsed(Duration d) {
    final totalSeconds = d.inSeconds;
    final mins = totalSeconds ~/ 60;
    final secs = (totalSeconds % 60).toString().padLeft(2, '0');
    return '${mins}m ${secs}s';
  }
}
