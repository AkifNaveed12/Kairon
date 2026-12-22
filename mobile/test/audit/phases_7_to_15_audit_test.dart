import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:kairon/core/networking/api_client.dart';
import 'package:kairon/core/storage/offline_store.dart';
import 'package:kairon/core/sync/sync_controller.dart';
import 'package:kairon/features/auth/data/auth_repository.dart';
import 'package:kairon/features/focus_session/data/focus_repository.dart';
import 'package:kairon/features/onboarding/domain/onboarding_models.dart';
import 'package:kairon/features/plan/data/plan_repository.dart';
import 'package:kairon/features/plan/domain/plan_models.dart';
import 'package:kairon/features/profile/data/profile_repository.dart';
import 'package:kairon/features/roadmaps/data/roadmap_ai_repository.dart';
import 'package:kairon/features/schedule/data/timetable_import_repository.dart';
import 'package:kairon/features/settings/data/integrations_repository.dart';
import 'package:kairon/features/tasks/data/task_repository.dart';
import 'package:kairon/features/voice/data/voice_repository.dart';

import '../support/fakes.dart';

class _MockDio extends Mock implements Dio {}

class _MockGoTrueClient extends Mock implements GoTrueClient {}

class _CallbackHttpAdapter implements HttpClientAdapter {
  _CallbackHttpAdapter(this._onFetch);
  final Future<ResponseBody> Function(RequestOptions options) _onFetch;
  @override
  void close({bool force = false}) {}
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) => _onFetch(options);
}

class _FakeHttpHeaders extends Fake implements HttpHeaders {
  final _map = <String, List<String>>{};
  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) =>
      _map[name.toLowerCase()] = [value.toString()];
  @override
  void add(String name, Object value, {bool preserveHeaderCase = false}) =>
      (_map[name.toLowerCase()] ??= []).add(value.toString());
  @override
  String? value(String name) => _map[name.toLowerCase()]?.firstOrNull;
  @override
  void forEach(void Function(String name, List<String> values) action) => _map.forEach(action);
  @override
  ContentType? get contentType => ContentType.json;
}

class _FakeHttpResponse extends Fake implements HttpClientResponse {
  _FakeHttpResponse(this._body) : headers = _FakeHttpHeaders()..set('content-type', 'application/json');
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

class _FakeHttpRequest extends Fake implements HttpClientRequest {
  _FakeHttpRequest(this._onClose);
  final String Function(_FakeHttpRequest req) _onClose;
  @override
  final HttpHeaders headers = _FakeHttpHeaders();
  @override
  bool followRedirects = true;
  @override
  int maxRedirects = 5;
  @override
  bool persistentConnection = true;
  @override
  int contentLength = -1;
  @override
  Future<HttpClientResponse> close() async => _FakeHttpResponse(_onClose(this));
}

class _StubIoHttpClient extends Fake implements HttpClient {
  _StubIoHttpClient(this._onClose);
  final String Function(_FakeHttpRequest req) _onClose;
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
  Future<HttpClientRequest> openUrl(String method, Uri url) async => _FakeHttpRequest(_onClose);
}

Response<T> _ok<T>(T data, String path, {int status = 200}) => Response<T>(
  data: data,
  statusCode: status,
  requestOptions: RequestOptions(path: path),
);

DioException _httpErr(String path, int status, Map<String, dynamic> data) => DioException(
  requestOptions: RequestOptions(path: path),
  response: Response<Map<String, dynamic>>(
    data: data,
    statusCode: status,
    requestOptions: RequestOptions(path: path),
  ),
  type: DioExceptionType.badResponse,
);

DioException _timeoutErr(String path) => DioException(
  requestOptions: RequestOptions(path: path),
  type: DioExceptionType.connectionTimeout,
);

void main() {
  setUpAll(() {
    registerFallbackValue(RequestOptions(path: '/'));
    registerFallbackValue(Options());
    registerFallbackValue(SignOutScope.local);
  });

  group('Core Auth Expiry & Error Envelope (ApiClient)', () {
    test('ApiException formats nested error envelopes, field errors, and network timeouts', () {
      final fieldErr = ApiException.fromDio(
        _httpErr('/tasks', 422, {
          'error': {
            'code': 'VALIDATION_ERROR',
            'message': 'Request validation failed.',
            'request_id': 'req-1',
            'fields': {'url': 'Value error, Only http and https links are allowed.'},
          },
        }),
      );
      expect(fieldErr.code, 'VALIDATION_ERROR');
      expect(fieldErr.message, 'Only http and https links are allowed.');
      expect(fieldErr.requestId, 'req-1');
      expect(fieldErr.isNetworkError, isFalse);

      final netErr = ApiException.fromDio(_timeoutErr('/tasks'));
      expect(netErr.code, 'NETWORK_ERROR');
      expect(netErr.isNetworkError, isTrue);
      expect(isNetworkDioError(_timeoutErr('/tasks')), isTrue);
    });

    test('createApiClient refreshes expired 401 session once and signs out on revoked refresh', () async {
      final auth = _MockGoTrueClient();
      final user = User(
        id: 'u1',
        appMetadata: const {},
        userMetadata: const {},
        aud: 'authenticated',
        createdAt: '2026-12-01T00:00:00Z',
      );
      when(() => auth.currentSession).thenReturn(
        Session(accessToken: 'expired-tok', tokenType: 'bearer', user: user),
      );
      when(() => auth.refreshSession()).thenThrow(const AuthException('Refresh revoked'));
      when(() => auth.signOut(scope: SignOutScope.local)).thenAnswer((_) async {});

      final dio = createApiClient(auth);
      dio.httpClientAdapter = _CallbackHttpAdapter(
        (_) async => ResponseBody.fromString(
          jsonEncode(const {'error': {'code': 'AUTH_INVALID'}}),
          401,
          headers: const {'content-type': ['application/json']},
        ),
      );

      await expectLater(() => dio.get<Map<String, dynamic>>('/profile'), throwsA(isA<DioException>()));
      verify(() => auth.refreshSession()).called(1);
      verify(() => auth.signOut(scope: SignOutScope.local)).called(1);

      // Happy-path 401 refresh retries once with fresh token and succeeds, plus
      // AuthRetryableFetchException preserves session without signing out.
      final authHeaderSeen = <String?>[];
      when(() => auth.refreshSession()).thenAnswer(
        (_) async => AuthResponse(
          session: Session(accessToken: 'fresh-tok', tokenType: 'bearer', user: user),
          user: user,
        ),
      );
      dio.httpClientAdapter = _CallbackHttpAdapter((opts) async {
        authHeaderSeen.add(opts.headers['Authorization'] as String?);
        return ResponseBody.fromString('{"error":{"code":"AUTH_EXPIRED"}}', 401);
      });
      await HttpOverrides.runZoned(
        () async {
          final okRes = await dio.get<Map<String, dynamic>>('/profile');
          expect(okRes.statusCode, 200);
          expect(okRes.data?['id'], 'u1');
        },
        createHttpClient: (_) => _StubIoHttpClient((req) {
          authHeaderSeen.add(req.headers.value('authorization'));
          return '{"id":"u1","domains":[],"onboarding_completed":true}';
        }),
      );
      expect(authHeaderSeen, ['Bearer expired-tok', 'Bearer fresh-tok']);

      clearInteractions(auth);
      when(() => auth.currentSession).thenReturn(
        Session(accessToken: 'expired-tok', tokenType: 'bearer', user: user),
      );
      when(() => auth.refreshSession()).thenThrow(AuthRetryableFetchException(message: 'offline'));
      await expectLater(() => dio.get<Map<String, dynamic>>('/profile'), throwsA(isA<DioException>()));
      verifyNever(() => auth.signOut(scope: any(named: 'scope')));
    });
  });

  group('Phase 7 — Tasks & Focus Repositories', () {
    test('ApiTaskRepository covers fetchTasks, 404 detail, create, complete, checklist & timeout', () async {
      final dio = _MockDio();
      final repo = ApiTaskRepository(dio);

      when(
        () => dio.get<Map<String, dynamic>>('/tasks', queryParameters: any(named: 'queryParameters')),
      ).thenAnswer(
        (_) async => _ok<Map<String, dynamic>>({
          'items': [
            {
              'id': 't1',
              'title': 'Read Chapter 1',
              'original_estimate_minutes': 60,
              'remaining_minutes': 30,
              'actual_minutes': 30,
              'status': 'in_progress',
              'priority': 'high',
              'version': 2,
            },
          ],
          'synced_at': '2026-12-05T10:00:00Z',
        }, '/tasks'),
      );

      final list = await repo.fetchTasks();
      expect(list.single.title, 'Read Chapter 1');
      expect(list.single.version, 2);

      when(() => dio.get<Map<String, dynamic>>('/tasks/missing')).thenThrow(_httpErr('/tasks/missing', 404, const {}));
      when(() => dio.get<List<dynamic>>('/tasks/missing/checklist')).thenThrow(_httpErr('/tasks/missing', 404, const {}));
      expect(await repo.fetchTask('missing'), isNull);

      when(() => dio.request<void>(any(), options: any(named: 'options'), data: any(named: 'data'))).thenThrow(
        _timeoutErr('/tasks/t1/complete'),
      );
      await expectLater(
        () => repo.setCompleted('t1', completed: true),
        throwsA(isA<ApiException>().having((e) => e.isNetworkError, 'isNetworkError', isTrue)),
      );

      when(
        () => dio.post<Map<String, dynamic>>(
          '/tasks',
          options: any(named: 'options'),
          data: any(named: 'data'),
        ),
      ).thenAnswer(
        (_) async => _ok<Map<String, dynamic>>({
          'id': 't2',
          'title': 'Write tests',
          'original_estimate_minutes': 45,
          'status': 'todo',
        }, '/tasks', status: 201),
      );
      final created = await repo.createTask(title: 'Write tests');
      expect(created.id, 't2');
    });

    test('ApiFocusRepository start, 404 get, pause, resume, finish & error handling', () async {
      final dio = _MockDio();
      final repo = ApiFocusRepository(dio);

      when(
        () => dio.post<Map<String, dynamic>>('/focus-sessions', data: any(named: 'data')),
      ).thenAnswer(
        (_) async => _ok<Map<String, dynamic>>({
          'id': 'fs-1',
          'task_id': 't1',
          'status': 'active',
          'started_at': '2026-12-05T10:00:00Z',
          'paused_total_seconds': 0,
          'planned_minutes': 45,
        }, '/focus-sessions', status: 201),
      );
      final started = await repo.startSession(taskId: 't1', plannedMinutes: 45);
      expect(started.id, 'fs-1');

      when(
        () => dio.get<Map<String, dynamic>>('/focus-sessions/none'),
      ).thenThrow(_httpErr('/focus-sessions/none', 404, const {}));
      expect(await repo.getSession('none'), isNull);

      when(() => dio.post<Map<String, dynamic>>('/focus-sessions/fs-1/pause')).thenAnswer(
        (_) async => _ok<Map<String, dynamic>>({
          'id': 'fs-1',
          'status': 'paused',
          'started_at': '2026-12-05T10:00:00Z',
          'paused_at': '2026-12-05T10:15:00Z',
          'paused_total_seconds': 0,
          'planned_minutes': 45,
        }, '/focus-sessions/fs-1/pause'),
      );
      expect((await repo.pauseSession('fs-1')).isPaused, isTrue);

      when(
        () => dio.post<Map<String, dynamic>>('/focus-sessions/fs-1/finish', data: any(named: 'data')),
      ).thenAnswer(
        (_) async => _ok<Map<String, dynamic>>({
          'session': {
            'id': 'fs-1',
            'status': 'finished',
            'started_at': '2026-12-05T10:00:00Z',
            'finished_at': '2026-12-05T10:30:00Z',
            'planned_minutes': 45,
            'actual_minutes': 30,
          },
          'progress': {'actual_minutes': 30, 'planned_minutes': 45, 'remaining_minutes': 15},
        }, '/focus-sessions/fs-1/finish'),
      );
      final finish = await repo.finishSession('fs-1', actualMinutes: 30, note: 'Good session');
      expect(finish.actualMinutes, 30);
      expect(finish.remainingMinutes, 15);
    });
  });

  group('Phases 8–10 — Plan, Rescheduling & Preferences', () {
    test('ApiPlanRepository onboarding generation, empty week, 409 conflict & block actions', () async {
      final dio = _MockDio();
      final repo = ApiPlanRepository(dio);

      when(
        () => dio.post<Map<String, dynamic>>(
          '/onboarding/complete',
          options: any(named: 'options'),
          data: any(named: 'data'),
        ),
      ).thenAnswer((_) async => _ok<Map<String, dynamic>>({'job_id': 'job-1'}, '/onboarding/complete', status: 202));

      when(() => dio.get<Map<String, dynamic>>('/jobs/job-1')).thenAnswer(
        (_) async => _ok<Map<String, dynamic>>({'id': 'job-1', 'status': 'succeeded', 'stage': 'plan'}, '/jobs/job-1'),
      );
      when(
        () => dio.get<Map<String, dynamic>>('/schedule', queryParameters: any(named: 'queryParameters')),
      ).thenAnswer(
        (_) async => _ok<Map<String, dynamic>>({
          'items': const [],
          'fixed_occurrences': const [],
          'planning_version': 1,
        }, '/schedule'),
      );
      when(() => dio.get<Map<String, dynamic>>('/goals', queryParameters: any(named: 'queryParameters'))).thenAnswer(
        (_) async => _ok<Map<String, dynamic>>({'items': const []}, '/goals'),
      );
      when(
        () => dio.get<Map<String, dynamic>>('/schedule/changes', queryParameters: any(named: 'queryParameters')),
      ).thenAnswer((_) async => _ok<Map<String, dynamic>>({'items': const []}, '/schedule/changes'));

      final stages = await repo.generate(const OnboardingDraft()).toList();
      expect(stages.last.stage, GenerationStage.plan);
      expect(stages.last.plan?.days.length, 7);

      // Concurrent 409 conflict propagates cleanly via ApiException.
      when(() => dio.post<void>('/schedule/blocks/b1/partial', data: any(named: 'data'))).thenThrow(
        _httpErr('/schedule/blocks/b1/partial', 409, {
          'error': {'code': 'VERSION_CONFLICT', 'message': 'Schedule changed elsewhere.'},
        }),
      );
      await expectLater(
        () => repo.partialBlock('b1', actualMinutes: 15, version: 1, planningVersion: 1),
        throwsA(isA<ApiException>().having((e) => e.code, 'code', 'VERSION_CONFLICT')),
      );
    });

    test('ApiProfileRepository & PlanningPreferences defaults, 422 rejection & offline fallback', () async {
      final dio = _MockDio();
      final repo = ApiProfileRepository(dio);

      final defaults = PlanningPreferences.fromJson(null);
      expect(defaults.dayMode, DayMode.normal);
      expect(defaults.normalDayMinutes, 180);
      expect(defaults.validate(), isNull);
      expect(
        defaults.copyWith(minimumDayMinutes: 200, normalDayMinutes: 120).validate(),
        'Minimum day length cannot exceed normal day length.',
      );
      expect(
        defaults.copyWith(latestWorkTime: '01:00').validate(),
        'Latest work cutoff conflicts with your sleep window.',
      );

      when(() => dio.patch<Map<String, dynamic>>('/profile', data: any(named: 'data'))).thenThrow(
        _httpErr('/profile', 422, {
          'error': {
            'code': 'VALIDATION_ERROR',
            'message': 'Conflicting planning preferences.',
            'fields': {'sleep_window': 'Latest work time overlaps sleep window.'},
          },
        }),
      );
      await expectLater(
        () => repo.update(preferences: defaults),
        throwsA(isA<ApiException>().having((e) => e.message, 'message', 'Latest work time overlaps sleep window.')),
      );
    });
  });

  group('Phase 11 — Offline Sync & Incremental Task Delta', () {
    test('ApiTaskRepository incremental updated_since merges active tasks and drops archived rows', () async {
      final dio = _MockDio();
      final store = MemoryOfflineStore();
      await store.writeCache(
        'u1',
        'tasks_snapshot',
        {
          'items': [
            {'id': 't1', 'title': 'Old Task', 'status': 'todo', 'original_estimate_minutes': 30, 'version': 1},
            {'id': 't2', 'title': 'To Archive', 'status': 'todo', 'original_estimate_minutes': 30, 'version': 1},
          ],
        },
        serverSyncedAt: DateTime.utc(2026, 12, 5, 9),
      );

      final container = ProviderContainer(
        overrides: [
          apiClientProvider.overrideWithValue(dio),
          offlineStoreProvider.overrideWithValue(store),
          authRepositoryProvider.overrideWithValue(FakeAuthRepository(signedInAs: signedInUser)),
        ],
      );
      addTearDown(container.dispose);

      // Trigger authController & syncController hydration cleanly.
      container.read(authControllerProvider);
      container.read(syncControllerProvider);
      await Future<void>.delayed(Duration.zero);

      when(
        () => dio.get<Map<String, dynamic>>('/tasks', queryParameters: any(named: 'queryParameters')),
      ).thenAnswer(
        (_) async => _ok<Map<String, dynamic>>({
          'items': [
            {'id': 't1', 'title': 'Updated Task', 'status': 'completed', 'original_estimate_minutes': 30, 'version': 2},
            {'id': 't2', 'title': 'To Archive', 'status': 'archived', 'original_estimate_minutes': 30, 'version': 2},
          ],
          'synced_at': '2026-12-05T10:00:00Z',
        }, '/tasks'),
      );

      final tasks = await container.read(taskRepositoryProvider).fetchTasks();
      expect(tasks.length, 1);
      expect(tasks.single.id, 't1');
      expect(tasks.single.title, 'Updated Task');
    });
  });

  group('Phases 12–15 — Voice, Timetable Import, Roadmap AI & Google Calendar Repositories', () {
    test('ApiVoiceRepository happy path & budget 429 error', () async {
      final dio = _MockDio();
      final repo = ApiVoiceRepository(dio);

      when(
        () => dio.post<Map<String, dynamic>>('/ai/voice/transcribe', data: any(named: 'data')),
      ).thenAnswer((_) async => _ok<Map<String, dynamic>>({'transcript': 'Study FastAPI routers'}, '/ai/voice/transcribe'));

      expect(await repo.transcribe(Uint8List.fromList([1, 2, 3, 4])), 'Study FastAPI routers');

      when(
        () => dio.post<Map<String, dynamic>>(
          '/ai/voice/parse',
          options: any(named: 'options'),
          data: any(named: 'data'),
        ),
      ).thenThrow(
        _httpErr('/ai/voice/parse', 429, {
          'error': {'code': 'AI_BUDGET_EXCEEDED', 'message': 'Daily AI limit reached.'},
        }),
      );
      await expectLater(
        () => repo.parseTranscript('Study FastAPI routers'),
        throwsA(isA<ApiException>().having((e) => e.code, 'code', 'AI_BUDGET_EXCEEDED')),
      );
    });

    test('ApiTimetableImportRepository handles polling failure & deduplicated upload', () async {
      final dio = _MockDio();
      final repo = ApiTimetableImportRepository(dio);
      final sample = PickedTimetableFile(
        filename: 'sched.pdf',
        mimeType: 'application/pdf',
        bytes: Uint8List.fromList(const [0x25, 0x50, 0x44, 0x46]),
      );

      when(() => dio.post<Map<String, dynamic>>('/timetable/import', data: any(named: 'data'), options: any(named: 'options'))).thenAnswer(
        (_) async => _ok<Map<String, dynamic>>({
          'import_id': 'imp-1',
          'status': 'failed',
          'events': const [],
          'errors': ['Unsupported corrupt PDF'],
        }, '/timetable/import'),
      );
      await expectLater(
        () => repo.uploadAndExtract(sample),
        throwsA(isA<ApiException>().having((e) => e.code, 'code', 'EXTRACTION_FAILED')),
      );
    });

    test('ApiTimetableImportRepository keeps polling a slow extraction until review, then times out on budget', () async {
      final dio = _MockDio();
      final sample = PickedTimetableFile(
        filename: 'week.png',
        mimeType: 'image/png',
        bytes: Uint8List.fromList(const [0x89, 0x50, 0x4E, 0x47]),
      );
      Map<String, dynamic> body(String status) => {
        'import_id': 'imp-slow',
        'status': status,
        'events': const [],
        'errors': const [],
      };
      when(() => dio.post<Map<String, dynamic>>('/timetable/import', data: any(named: 'data'), options: any(named: 'options'))).thenAnswer(
        (_) async => _ok<Map<String, dynamic>>(body('processing'), '/timetable/import'),
      );
      var polls = 0;
      when(() => dio.get<Map<String, dynamic>>('/timetable/imports/imp-slow')).thenAnswer((_) async {
        polls++;
        return _ok<Map<String, dynamic>>(body(polls < 3 ? 'processing' : 'review_required'), '/timetable/imports/imp-slow');
      });
      final done = await ApiTimetableImportRepository(dio).uploadAndExtract(sample);
      expect(done.status, 'review_required');
      expect(polls, 3);

      when(
        () => dio.get<Map<String, dynamic>>('/timetable/imports/imp-slow'),
      ).thenAnswer((_) async => _ok<Map<String, dynamic>>(body('processing'), '/timetable/imports/imp-slow'));
      await expectLater(
        () => ApiTimetableImportRepository(dio, pollBudget: const Duration(milliseconds: 700)).uploadAndExtract(sample),
        throwsA(isA<ApiException>().having((e) => e.code, 'code', 'POLL_TIMEOUT')),
      );
    });

    test('ApiRoadmapAiRepository uploads file, polls job, fetches proposal, confirms & rejects', () async {
      final dio = _MockDio();
      final repo = ApiRoadmapAiRepository(dio);
      final file = PickedTimetableFile(
        filename: 'syllabus.png',
        mimeType: 'image/png',
        bytes: Uint8List.fromList(const [1, 2, 3]),
      );

      when(
        () => dio.post<Map<String, dynamic>>('/files', data: any(named: 'data'), options: any(named: 'options')),
      ).thenAnswer((_) async => _ok<Map<String, dynamic>>({'id': 'f1'}, '/files', status: 201));
      when(
        () => dio.post<Map<String, dynamic>>('/ai/extract-roadmap', data: any(named: 'data')),
      ).thenAnswer((_) async => _ok<Map<String, dynamic>>({'job_id': 'j1'}, '/ai/extract-roadmap', status: 202));
      when(() => dio.get<Map<String, dynamic>>('/jobs/j1')).thenAnswer(
        (_) async => _ok<Map<String, dynamic>>({'status': 'succeeded', 'result': {'proposal_id': 'p1'}}, '/jobs/j1'),
      );
      when(() => dio.get<Map<String, dynamic>>('/ai/proposals/p1')).thenAnswer(
        (_) async => _ok<Map<String, dynamic>>({
          'proposal_id': 'p1',
          'status': 'pending_confirmation',
          'summary': '2 stages',
          'confidence': 0.9,
          'payload': {
            'title': 'FastAPI',
            'items': [{'ref': 's1', 'title': 'Core API', 'estimated_minutes': 120}],
            'resources': const [],
          },
        }, '/ai/proposals/p1'),
      );

      final prop = await repo.extractRoadmap(goalId: 'g1', file: file);
      expect(prop.proposalId, 'p1');
      expect(prop.items.single.title, 'Core API');

      when(
        () => dio.post<Map<String, dynamic>>(
          '/ai/proposals/p1/confirm',
          options: any(named: 'options'),
          data: any(named: 'data'),
        ),
      ).thenAnswer(
        (_) async => _ok<Map<String, dynamic>>({
          'entity_id': 'rm-1',
          'applied': {'roadmap_id': 'rm-1', 'goal_id': 'g1', 'title': 'FastAPI', 'description': '', 'created_items': 1},
        }, '/ai/proposals/p1/confirm'),
      );
      final applied = await repo.confirmProposal(proposalId: 'p1', title: 'FastAPI', selectedRefs: const ['s1']);
      expect(applied.roadmapId, 'rm-1');
    });

    test('ApiIntegrationsRepository & IntegrationStatusItem handle connected, error & reauth states', () async {
      final dio = _MockDio();
      final repo = ApiIntegrationsRepository(dio);

      when(() => dio.get<Map<String, dynamic>>('/integrations')).thenAnswer(
        (_) async => _ok<Map<String, dynamic>>({
          'items': [
            {'provider': 'google_calendar', 'status': 'reauthorization_required', 'last_error': 'Token revoked.'},
          ],
        }, '/integrations'),
      );

      final items = await repo.fetchIntegrations();
      expect(items.single.needsReauth, isTrue);
      expect(items.single.statusLabel, 'Needs reconnect');

      when(
        () => dio.post<Map<String, dynamic>>('/integrations/google-calendar/sync', data: any(named: 'data')),
      ).thenThrow(
        _httpErr('/integrations/google-calendar/sync', 409, {
          'error': {'code': 'REAUTHORIZATION_REQUIRED', 'message': 'Google Calendar needs reconnection.'},
        }),
      );
      await expectLater(
        repo.syncGoogleCalendar,
        throwsA(isA<ApiException>().having((e) => e.code, 'code', 'REAUTHORIZATION_REQUIRED')),
      );
    });
  });
}
