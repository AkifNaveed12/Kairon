import 'package:flutter_test/flutter_test.dart';
import 'package:kairon/core/utilities/date_time_utils.dart';

void main() {
  test('formatDuration', () {
    expect(formatDuration(const Duration(minutes: 45)), '45m');
    expect(formatDuration(const Duration(minutes: 120)), '2h');
    expect(formatDuration(const Duration(minutes: 75)), '1h 15m');
  });

  test('formatTimeRange uses 24h clock', () {
    expect(formatTimeRange(DateTime(2026, 1, 5, 17), DateTime(2026, 1, 5, 18, 15)), '17:00 – 18:15');
  });

  test('startOfWeek returns Monday', () {
    expect(startOfWeek(DateTime(2026, 12, 2, 15)), DateTime(2026, 11, 30)); // Wed → Mon
    expect(startOfWeek(DateTime(2026, 12, 6)), DateTime(2026, 11, 30)); // Sun → Mon
  });

  test('greetingFor', () {
    expect(greetingFor(DateTime(2026, 1, 1, 9)), 'Good morning');
    expect(greetingFor(DateTime(2026, 1, 1, 14)), 'Good afternoon');
    expect(greetingFor(DateTime(2026, 1, 1, 20)), 'Good evening');
  });
}
