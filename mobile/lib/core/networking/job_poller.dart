import 'package:dio/dio.dart';

import 'api_client.dart';

/// Polls `GET /jobs/{id}` until the background job finishes and returns its `result`.
///
/// Waits on a wall-clock [budget] (not a fixed attempt count) with gentle backoff: AI extraction on the server is
/// bounded to ~150 s, and a free-tier host may add a cold start on top. A job that ends `dead`/`failed` throws its
/// server-provided, user-readable error.
Future<Map<String, dynamic>> awaitJobResult(
  Dio api,
  String jobId, {
  Duration budget = const Duration(minutes: 4),
  required String timeoutMessage,
  required String failureMessage,
  Duration firstDelay = const Duration(milliseconds: 600),
}) async {
  final deadline = DateTime.now().add(budget);
  var delay = firstDelay;
  var job = (await api.get<Map<String, dynamic>>('/jobs/$jobId')).data!;
  while (_isPending(job['status']) && DateTime.now().isBefore(deadline)) {
    await Future<void>.delayed(delay);
    job = (await api.get<Map<String, dynamic>>('/jobs/$jobId')).data!;
    if (delay < const Duration(seconds: 3)) delay *= 1.5;
  }
  final status = job['status'];
  if (_isPending(status)) throw ApiException('POLL_TIMEOUT', timeoutMessage);
  final result = job['result'];
  if (status != 'succeeded' || result is! Map<String, dynamic>) {
    final error = (job['error'] as String?)?.trim();
    throw ApiException('JOB_FAILED', error == null || error.isEmpty ? failureMessage : error);
  }
  return result;
}

bool _isPending(Object? status) => status == 'queued' || status == 'running';
