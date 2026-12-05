import 'package:flutter/foundation.dart';

@immutable
class TelemetryEvent {
  const TelemetryEvent({required this.kind, required this.message, required this.timestamp});

  final String kind;
  final String message;
  final DateTime timestamp;
}

/// Sanitized client error/breadcrumb hook (`planning.md` §40). Never stores tokens or raw user text.
abstract final class AppTelemetry {
  static const int maxEvents = 50;
  static final List<TelemetryEvent> _recent = [];
  static final RegExp _bearerRe = RegExp(r'Bearer\s+[A-Za-z0-9\-._~+/]+=*', caseSensitive: false);
  static final RegExp _emailRe = RegExp(r'[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}');

  static bool sentryConfigured = false;
  static List<TelemetryEvent> get recentEvents => List.unmodifiable(_recent);

  static String sanitizeMessage(String input) =>
      input.replaceAll(_bearerRe, 'Bearer [REDACTED]').replaceAll(_emailRe, '[EMAIL]');

  static void recordBreadcrumb(String kind, String message) {
    if (_recent.length >= maxEvents) _recent.removeAt(0);
    _recent.add(TelemetryEvent(kind: kind, message: sanitizeMessage(message), timestamp: DateTime.now().toUtc()));
  }

  static void captureError(Object error, [StackTrace? stack]) {
    recordBreadcrumb('error', '${error.runtimeType}: ${sanitizeMessage(error.toString())}');
  }

  static void install({String dsn = ''}) {
    sentryConfigured = dsn.trim().isNotEmpty;
    final previousFlutterError = FlutterError.onError;
    FlutterError.onError = (details) {
      captureError(details.exception, details.stack);
      previousFlutterError?.call(details);
    };
    PlatformDispatcher.instance.onError = (error, stack) {
      captureError(error, stack);
      return false;
    };
  }

  @visibleForTesting
  static void resetForTest() {
    _recent.clear();
    sentryConfigured = false;
  }
}
