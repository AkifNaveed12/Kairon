import 'dart:math';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/env.dart';

/// A backend error the UI can show (`message` is safe; it comes from the API error envelope).
class ApiException implements Exception {
  const ApiException(this.code, this.message, {this.statusCode, this.requestId});

  factory ApiException.fromDio(DioException e) {
    final data = e.response?.data;
    final error = data is Map && data['error'] is Map ? data['error'] as Map : const {};
    // A field error ("Only http and https links are allowed.") says more than "Request validation failed."
    final field = error['fields'] is Map ? (error['fields'] as Map).values.firstOrNull : null;
    final fieldText = field is String ? field : (field is List && field.isNotEmpty ? field.first.toString() : null);
    return ApiException(
      error['code'] as String? ?? (e.response == null ? 'NETWORK_ERROR' : 'UNKNOWN_ERROR'),
      fieldText?.replaceFirst('Value error, ', '') ??
          error['message'] as String? ??
          'Couldn’t reach Kairon. Check your connection and try again.',
      statusCode: e.response?.statusCode,
      requestId: error['request_id'] as String?,
    );
  }

  final String code;
  final String message;
  final int? statusCode;
  final String? requestId;

  bool get isNetworkError => code == 'NETWORK_ERROR';

  @override
  String toString() => 'ApiException($code, $statusCode, request $requestId)';
}

bool isNetworkDioError(DioException e) => e.response == null && e.type != DioExceptionType.cancel;

/// Per-request options for multipart file uploads: the 15 s default can cut off a multi-MB PDF or photo sent over a
/// mobile connection, and the server then forwards the file to private storage before it answers.
Options fileUploadOptions() =>
    Options(sendTimeout: const Duration(minutes: 2), receiveTimeout: const Duration(seconds: 60));

final apiClientProvider = Provider<Dio>((_) => createApiClient(Supabase.instance.client.auth));

/// Dio for the Kairon API: bearer token, request id, timeouts, and 401 → refresh once → retry once → sign out.
Dio createApiClient(GoTrueClient auth) {
  final dio = Dio(
    BaseOptions(
      baseUrl: Env.apiBaseUrl,
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 15),
      sendTimeout: const Duration(seconds: 15),
    ),
  );
  final retryClient = Dio(dio.options);
  dio.interceptors.add(
    QueuedInterceptorsWrapper(
      onRequest: (options, handler) {
        final token = auth.currentSession?.accessToken;
        if (token != null) options.headers['Authorization'] = 'Bearer $token';
        options.headers['X-Request-ID'] ??= _requestId();
        handler.next(options);
      },
      onError: (e, handler) async {
        if (e.response?.statusCode != 401) return handler.next(e);
        try {
          final failedAuth = e.requestOptions.headers['Authorization'] as String?;
          final currentToken = auth.currentSession?.accessToken;
          // If an earlier queued 401 already rotated the session token, reuse it instead of double-refreshing.
          final token = (currentToken != null && 'Bearer $currentToken' != failedAuth)
              ? currentToken
              : (await auth.refreshSession()).session?.accessToken;
          if (token == null) throw const AuthException('No session after refresh');
          final request = e.requestOptions..headers['Authorization'] = 'Bearer $token';
          // Retry once on a bare client: a second 401 is final and can't re-enter this queued handler.
          handler.resolve(await retryClient.fetch<dynamic>(request));
        } on DioException catch (retryError) {
          handler.next(retryError);
        } on AuthRetryableFetchException {
          handler.next(e); // offline or auth server unreachable: keep the session
        } catch (_) {
          // Refresh token revoked or expired: end the session; the router sends the user to Welcome.
          await auth.signOut(scope: SignOutScope.local);
          handler.next(e);
        }
      },
    ),
  );
  return dio;
}

final _random = Random.secure();
String _requestId() => List.generate(16, (_) => _random.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
