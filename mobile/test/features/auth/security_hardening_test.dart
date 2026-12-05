import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kairon/core/networking/api_client.dart';
import 'package:mocktail/mocktail.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _MockGoTrueClient extends Mock implements GoTrueClient {}

class _Adapter implements HttpClientAdapter {
  _Adapter(this._onFetch);
  final Future<ResponseBody> Function(RequestOptions options) _onFetch;
  @override
  void close({bool force = false}) {}
  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) =>
      _onFetch(options);
}

class _Headers extends Fake implements HttpHeaders {
  final _m = <String, List<String>>{};
  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) => _m[name.toLowerCase()] = [value.toString()];
  @override
  void add(String name, Object value, {bool preserveHeaderCase = false}) =>
      (_m[name.toLowerCase()] ??= []).add(value.toString());
  @override
  String? value(String name) => _m[name.toLowerCase()]?.firstOrNull;
  @override
  void forEach(void Function(String name, List<String> values) action) => _m.forEach(action);
  @override
  ContentType? get contentType => ContentType.json;
}

class _Resp extends Fake implements HttpClientResponse {
  _Resp(this._body) : headers = _Headers()..set('content-type', 'application/json');
  final String _body;
  @override
  int get statusCode => 200;
  @override
  String get reasonPhrase => 'OK';
  @override
  int get contentLength => utf8.encode(_body).length;
  @override
  bool get isRedirect => false;
  @override
  bool get persistentConnection => false;
  @override
  HttpClientResponseCompressionState get compressionState => HttpClientResponseCompressionState.notCompressed;
  @override
  final HttpHeaders headers;
  @override
  List<RedirectInfo> get redirects => const [];
  @override
  Stream<R> cast<R>() => Stream<List<int>>.fromIterable([utf8.encode(_body)]).cast<R>();
  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) => Stream<List<int>>.fromIterable([utf8.encode(_body)]).listen(
    onData,
    onError: onError,
    onDone: onDone,
    cancelOnError: cancelOnError,
  );
}

class _Req extends Fake implements HttpClientRequest {
  @override
  final HttpHeaders headers = _Headers();
  @override
  bool followRedirects = true;
  @override
  int maxRedirects = 5;
  @override
  bool persistentConnection = true;
  @override
  int contentLength = -1;
  @override
  Future<HttpClientResponse> close() async => _Resp('{"ok":true}');
}

class _Http extends Fake implements HttpClient {
  @override
  Duration? connectionTimeout;
  @override
  Duration idleTimeout = const Duration(seconds: 15);
  @override
  int? maxConnectionsPerHost;
  @override
  bool autoUncompress = true;
  @override
  void close({bool force = false}) {}
  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async => _Req();
}

void main() {
  test('ApiException handles list-valued field errors safely without TypeError', () {
    final err = ApiException.fromDio(
      DioException(
        requestOptions: RequestOptions(path: '/profile'),
        response: Response<Map<String, dynamic>>(
          requestOptions: RequestOptions(path: '/profile'),
          statusCode: 422,
          data: const {
            'error': {
              'code': 'VALIDATION_ERROR',
              'message': 'Fallback',
              'fields': {
                'domains': ['Select at least one area.'],
              },
            },
          },
        ),
      ),
    );
    expect(err.message, 'Select at least one area.');
  });

  test('Concurrent 401 responses call refreshSession only once and reuse rotated bearer token', () async {
    final auth = _MockGoTrueClient();
    final user = User(
      id: 'u1',
      appMetadata: const {},
      userMetadata: const {},
      aud: 'authenticated',
      createdAt: '2026-12-01T00:00:00Z',
    );
    var activeToken = 'stale-tok';
    when(() => auth.currentSession).thenAnswer(
      (_) => Session(accessToken: activeToken, tokenType: 'bearer', user: user),
    );
    when(() => auth.refreshSession()).thenAnswer((_) async {
      await Future<void>.delayed(const Duration(milliseconds: 20));
      activeToken = 'rotated-tok';
      return AuthResponse(
        session: Session(accessToken: 'rotated-tok', tokenType: 'bearer', user: user),
        user: user,
      );
    });

    final dio = createApiClient(auth);
    dio.httpClientAdapter = _Adapter((_) async => ResponseBody.fromString('{"error":{"code":"AUTH_INVALID"}}', 401));

    await HttpOverrides.runZoned(() async {
      final results = await Future.wait([
        dio.get<Map<String, dynamic>>('/profile'),
        dio.get<Map<String, dynamic>>('/goals'),
      ]);
      expect(results.every((r) => r.statusCode == 200), isTrue);
    }, createHttpClient: (_) => _Http());

    verify(() => auth.refreshSession()).called(1);
  });
}
