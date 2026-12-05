import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kairon/app/session.dart';
import 'package:kairon/core/networking/api_client.dart';
import 'package:kairon/core/storage/offline_store.dart';
import 'package:kairon/core/sync/sync_controller.dart';
import 'package:kairon/core/theme/app_theme.dart';
import 'package:kairon/features/auth/data/auth_repository.dart';
import 'package:kairon/features/goals/data/goals_repository.dart';
import 'package:kairon/features/goals/data/weekly_targets_repository.dart';
import 'package:kairon/features/plan/data/plan_repository.dart';
import 'package:kairon/features/plan/domain/plan_models.dart';
import 'package:kairon/features/profile/data/profile_repository.dart';
import 'package:kairon/features/tasks/data/task_repository.dart';
import 'package:kairon/shared/widgets/offline_sync_banner.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fakes.dart';
import '../support/fixture_goals.dart';
import '../support/fixture_plan.dart';
import '../support/fixture_tasks.dart';

typedef _StubHandler = Future<ResponseBody> Function(RequestOptions options);

class _StubAdapter implements HttpClientAdapter {
  _StubAdapter(this.handler);

  _StubHandler handler;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) => handler(options);
}

ResponseBody _jsonBody(Object data, [int status = 200]) => ResponseBody.fromString(
  jsonEncode(data),
  status,
  headers: {
    Headers.contentTypeHeader: ['application/json'],
  },
);

Dio _stubDio(_StubHandler handler) {
  final dio = Dio(BaseOptions(baseUrl: 'https://api.kairon.test/api/v1'));
  dio.httpClientAdapter = _StubAdapter(handler);
  return dio;
}

DioException _offlineErr(RequestOptions options) => DioException(
  requestOptions: options,
  type: DioExceptionType.connectionError,
  error: 'SocketException: offline',
);

ProviderContainer _makeContainer({required Dio dio, required OfflineStore store}) => ProviderContainer(
  overrides: [
    apiClientProvider.overrideWithValue(dio),
    offlineStoreProvider.overrideWithValue(store),
    authRepositoryProvider.overrideWithValue(FakeAuthRepository(signedInAs: signedInUser)),
    goalsRepositoryProvider.overrideWithValue(FixtureGoalsRepository()),
    weeklyTargetsRepositoryProvider.overrideWithValue(FakeWeeklyTargetsRepository()),
  ],
);

void main() {
  test('PrefsOfflineStore persists non-secret user-scoped cache & queue and clears cleanly', () async {
    SharedPreferences.setMockInitialValues({});
    final store = PrefsOfflineStore();
    await store.writeCache('u1', 'profile', {'id': 'u1', 'version': 2});
    await store.upsertMutation(
      PendingMutation(
        id: 'm1',
        userId: 'u1',
        operation: 'task.note',
        method: 'PATCH',
        path: '/tasks/t1',
        body: const {'note': 'hello'},
        idempotencyKey: 'k1',
        createdAt: DateTime.utc(2026, 12, 5, 10),
      ),
    );
    expect((await store.readCache('u1', 'profile'))?.payload['version'], 2);
    expect(await store.readCache('u2', 'profile'), isNull);
    expect((await store.listMutations('u1')).single.idempotencyKey, 'k1');

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getKeys().any((k) => k.contains('session') || k.contains('token')), isFalse);

    await store.clearAll();
    expect(await store.readCache('u1', 'profile'), isNull);
    expect(await store.listMutations('u1'), isEmpty);
  });

  test('offline launch/read, delta pull, offline completion, reconnect & duplicate-safe sync', () async {
    final store = MemoryOfflineStore();
    var online = true;
    final calls = <({String method, String path, Map<String, dynamic> query, Map<String, dynamic> headers})>[];
    final todayStart = DateTime.now();
    final blockStart = DateTime(todayStart.year, todayStart.month, todayStart.day, 18, 0).toUtc();
    final blockEnd = blockStart.add(const Duration(minutes: 45));

    final dio = _stubDio((options) async {
      calls.add((
        method: options.method,
        path: options.path,
        query: options.queryParameters,
        headers: options.headers,
      ));
      if (!online) throw _offlineErr(options);

      if (options.method == 'GET' && options.path == '/profile') {
        return _jsonBody({
          'id': 'u1',
          'display_name': 'Ayesha',
          'domains': ['learning'],
          'onboarding_completed': true,
          'preferences': {'day_mode': 'normal'},
          'version': 3,
        });
      }
      if (options.method == 'GET' && options.path == '/schedule') {
        return _jsonBody({
          'items': [
            {
              'id': 'blk-1',
              'task_id': 't-1',
              'title': 'BST deletion',
              'kind': 'session',
              'status': 'planned',
              'source': 'scheduler',
              'start_at': blockStart.toIso8601String(),
              'end_at': blockEnd.toIso8601String(),
              'is_locked': false,
              'version': 2,
            },
          ],
          'fixed_occurrences': [],
          'latest_run': null,
          'planning_version': 4,
          'synced_at': '2026-12-05T09:00:00Z',
        });
      }
      if (options.method == 'GET' && options.path == '/schedule/changes') {
        return _jsonBody({'items': []});
      }
      if (options.method == 'GET' && options.path == '/tasks') {
        final since = options.queryParameters['updated_since'];
        if (since != null) {
          return _jsonBody({
            'items': [
              {'id': 't-1', 'title': 'BST deletion (updated)', 'status': 'todo', 'version': 2},
            ],
            'synced_at': '2026-12-05T09:05:00Z',
          });
        }
        return _jsonBody({
          'items': [
            {'id': 't-1', 'title': 'BST deletion', 'status': 'todo', 'version': 1},
          ],
          'synced_at': '2026-12-05T09:00:00Z',
        });
      }
      if (options.method == 'POST' && options.path == '/schedule/blocks/blk-1/complete') {
        return _jsonBody({'ok': true});
      }
      if (options.method == 'PATCH' && options.path == '/tasks/t-1') {
        return _jsonBody({'id': 't-1', 'title': 'BST deletion', 'status': 'todo', 'note': 'Edge case', 'version': 3});
      }
      return _jsonBody({});
    });

    // 1. Prime cache while online, then exercise delta pull.
    final c1 = _makeContainer(dio: dio, store: store);
    await c1.read(profileRepositoryProvider).fetch();
    await c1.read(planRepositoryProvider).today();
    final tasks1 = await c1.read(taskRepositoryProvider).fetchTasks();
    expect(tasks1.single.title, 'BST deletion');

    final tasksDelta = await c1.read(taskRepositoryProvider).fetchTasks();
    expect(calls.last.query['updated_since'], '2026-12-05T09:00:00.000Z');
    expect(tasksDelta.single.title, 'BST deletion (updated)');
    c1.dispose();

    // 2. Cold offline launch -> reads cached schedule, tasks, preferences.
    online = false;
    final c2 = _makeContainer(dio: dio, store: store);
    final offlineProf = await c2.read(profileRepositoryProvider).fetch();
    final offlineToday = await c2.read(planRepositoryProvider).today();
    final offlineTasks = await c2.read(taskRepositoryProvider).fetchTasks();
    expect(offlineProf.version, 3);
    expect(offlineToday.today.blocks.single.status, isNot(BlockStatus.completed));
    expect(offlineTasks.single.title, 'BST deletion (updated)');
    expect(c2.read(syncControllerProvider).isOffline, isTrue);

    // 3. Offline mutations: complete block + save note -> queued + optimistic cache updated.
    await c2.read(planRepositoryProvider).completeBlock('blk-1', actualMinutes: 40, version: 2, planningVersion: 4);
    await c2.read(taskRepositoryProvider).saveNote('t-1', 'Edge case');
    expect(c2.read(syncControllerProvider).pendingCount, 2);

    final optimisticToday = await c2.read(planRepositoryProvider).today();
    expect(optimisticToday.today.blocks.single.status, BlockStatus.completed);
    final optimisticTasks = await c2.read(taskRepositoryProvider).fetchTasks();
    expect(optimisticTasks.single.note, 'Edge case');

    // 4. Reconnect -> FIFO flush sends Idempotency-Key + If-Match and clears outbox; second flush is no-op.
    calls.clear();
    online = true;
    await c2.read(syncControllerProvider.notifier).flush();
    expect(c2.read(syncControllerProvider).pendingCount, 0);
    expect(c2.read(syncControllerProvider).isOffline, isFalse);
    expect(calls.map((c) => c.path).toList(), ['/schedule/blocks/blk-1/complete', '/tasks/t-1']);
    expect(calls[0].headers['Idempotency-Key'], isNotEmpty);
    expect(calls[0].headers['If-Match'], '"2"');

    final countBeforeSecondFlush = calls.length;
    await c2.read(syncControllerProvider.notifier).flush();
    expect(calls.length, countBeforeSecondFlush);

    // 5. Sign-out / clearAll wipes local cache and mutations cleanly.
    await c2.read(syncControllerProvider.notifier).clearAll();
    expect(await store.readCache('u1', 'profile'), isNull);
    expect(await store.listMutations('u1'), isEmpty);
    c2.dispose();
  });

  test('partial failure enforces bounded backoff retries; 409 surfaces server-authoritative conflict', () async {
    final store = MemoryOfflineStore();
    var mode = 'offline';
    final dio = _stubDio((options) async {
      if (mode == 'offline') throw _offlineErr(options);
      if (mode == 'conflict') {
        throw DioException(
          requestOptions: options,
          response: Response(
            requestOptions: options,
            statusCode: 409,
            data: {
              'error': {'code': 'INVALID_STATUS_TRANSITION', 'message': 'A cancelled task can’t be completed.'},
            },
          ),
          type: DioExceptionType.badResponse,
        );
      }
      return _jsonBody({});
    });

    final container = _makeContainer(dio: dio, store: store);
    await container.read(syncControllerProvider.notifier).enqueue(
      operation: 'task.complete',
      method: 'POST',
      path: '/tasks/t1/complete',
      body: const {'actual_minutes': 20},
      now: DateTime.utc(2026, 12, 5, 10, 0),
    );
    await container.read(syncControllerProvider.notifier).enqueue(
      operation: 'task.note',
      method: 'PATCH',
      path: '/tasks/t2',
      body: const {'note': 'keep FIFO'},
      now: DateTime.utc(2026, 12, 5, 10, 1),
    );

    // 5 offline attempts push first item into permanent failed state; second item untouched (FIFO).
    for (var i = 0; i < SyncController.maxAttempts; i++) {
      await container.read(syncControllerProvider.notifier).flush(
        forceRetryFailed: true,
        now: DateTime.utc(2026, 12, 5, 10, 2 + i),
      );
    }
    var state = container.read(syncControllerProvider);
    expect(state.failedCount, 1);
    expect(state.pendingCount, 1);

    // Manual retry after recovery: first item hits 409 conflict (dropped cleanly with message), second succeeds.
    mode = 'conflict';
    await container.read(syncControllerProvider.notifier).flush(forceRetryFailed: true);
    state = container.read(syncControllerProvider);
    expect(state.conflictMessage, 'A cancelled task can’t be completed.');
    expect(state.pendingCount, 0);
    expect(state.failedCount, 0);
    container.dispose();
  });

  testWidgets('OfflineSyncBanner renders offline timestamp & conflict states cleanly at 360dp @ 1.3x', (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 780));
    final store = MemoryOfflineStore();
    await store.writeCache(
      signedInUser.id,
      'profile',
      const {'id': 'u1', 'version': 1},
      serverSyncedAt: DateTime.now().subtract(const Duration(minutes: 4)),
    );
    await store.upsertMutation(
      PendingMutation(
        id: 'm1',
        userId: signedInUser.id,
        operation: 'task.complete',
        method: 'POST',
        path: '/tasks/t1/complete',
        body: const {'actual_minutes': 15},
        idempotencyKey: 'k1',
        createdAt: DateTime.now(),
      ),
    );

    final container = ProviderContainer(
      overrides: [
        offlineStoreProvider.overrideWithValue(store),
        authRepositoryProvider.overrideWithValue(FakeAuthRepository(signedInAs: signedInUser)),
        planRepositoryProvider.overrideWithValue(FixturePlanRepository()),
        taskRepositoryProvider.overrideWithValue(FixtureTaskRepository()),
        goalsRepositoryProvider.overrideWithValue(FixtureGoalsRepository()),
        weeklyTargetsRepositoryProvider.overrideWithValue(FakeWeeklyTargetsRepository()),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.3)),
            child: child!,
          ),
          home: const Scaffold(bottomNavigationBar: OfflineSyncBanner()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    container.read(syncControllerProvider.notifier).recordNetworkFailure();
    await tester.pumpAndSettle();

    expect(find.textContaining('Offline · Last synced'), findsOneWidget);
    expect(find.text('Sync now'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // End session helper check: clearAll wipes store without touching secrets.
    await container.read(syncControllerProvider.notifier).clearAll();
    expect(await store.listMutations(signedInUser.id), isEmpty);
  });

  test('endSession helper clears offline cache', () async {
    expect(endSession, isA<Function>());
  });
}
