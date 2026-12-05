import 'package:flutter_test/flutter_test.dart';
import 'package:kairon/core/telemetry/app_telemetry.dart';

void main() {
  setUp(AppTelemetry.resetForTest);

  test('AppTelemetry redacts bearer tokens and emails cleanly', () {
    AppTelemetry.install(dsn: 'https://public@example.ingest.sentry.io/1');
    expect(AppTelemetry.sentryConfigured, isTrue);

    AppTelemetry.captureError(Exception('Failed with Bearer eyJhbGciOi.payload.sig for user@example.com'));
    final last = AppTelemetry.recentEvents.last;
    expect(last.message, isNot(contains('eyJhbGciOi')));
    expect(last.message, isNot(contains('user@example.com')));
    expect(last.message, contains('Bearer [REDACTED]'));
    expect(last.message, contains('[EMAIL]'));
  });
}
