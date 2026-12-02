import 'package:flutter_test/flutter_test.dart';
import 'package:kairon/features/focus_session/domain/focus_timer.dart';

void main() {
  test('FocusSessionTimer tracks elapsed time across simulated backgrounding and pause/resume', () {
    final t0 = DateTime(2026, 12, 2, 17, 0, 0);
    var timer = FocusSessionTimer.start(plannedDuration: const Duration(minutes: 45), now: t0);

    // 16m 15s passes (e.g. app backgrounded and resumed).
    final t1 = t0.add(const Duration(minutes: 16, seconds: 15));
    expect(timer.elapsed(t1), const Duration(minutes: 16, seconds: 15));
    expect(timer.remaining(t1), const Duration(minutes: 28, seconds: 45));
    expect(FocusSessionTimer.formatCountdown(timer.remaining(t1)), '28:45');
    expect(FocusSessionTimer.formatElapsed(timer.elapsed(t1)), '16m 15s');

    // Pause for 5 minutes — elapsed must not advance while paused.
    timer = timer.pause(t1);
    final t2 = t1.add(const Duration(minutes: 5));
    expect(timer.isRunning, isFalse);
    expect(timer.elapsed(t2), const Duration(minutes: 16, seconds: 15));

    // Resume and run another 10 seconds.
    timer = timer.resume(t2);
    final t3 = t2.add(const Duration(seconds: 10));
    expect(timer.isRunning, isTrue);
    expect(timer.elapsed(t3), const Duration(minutes: 16, seconds: 25));
  });
}
