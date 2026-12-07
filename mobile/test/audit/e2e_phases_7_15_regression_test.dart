import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kairon/app/app.dart';
import 'package:kairon/core/networking/api_client.dart';
import 'package:kairon/core/routing/app_router.dart';
import 'package:kairon/core/storage/offline_store.dart';
import 'package:kairon/core/sync/sync_controller.dart';
import 'package:kairon/features/auth/data/auth_repository.dart';
import 'package:kairon/features/plan/presentation/screens/plan_screen.dart';
import 'package:kairon/features/settings/presentation/screens/settings_screen.dart';
import 'package:kairon/features/today/presentation/screens/today_screen.dart';

import '../support/fakes.dart';

class _RouterAdapter implements HttpClientAdapter {
  _RouterAdapter(this.onRequest);
  final Future<ResponseBody> Function(RequestOptions options) onRequest;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) => onRequest(options);
}

ResponseBody _jsonBody(Object data, {int status = 200}) => ResponseBody.fromString(
  jsonEncode(data),
  status,
  headers: const {
    'content-type': ['application/json'],
  },
);

void main() {
  testWidgets('E2E regression: real Api* repositories drive unmodified UI across Phases 7-15', (tester) async {
    await tester.binding.setSurfaceSize(const Size(412, 915));
    final store = MemoryOfflineStore();
    var networkDown = false;
    final seenRequests = <String>[];
    var gcalSynced = false;
    var blockStatus = 'planned';

    final now = DateTime.now();
    final blockStart = DateTime(now.year, now.month, now.day, 23, 0).toUtc();
    final blockEnd = blockStart.add(const Duration(minutes: 45));

    final dio = Dio(BaseOptions(baseUrl: 'https://api.kairon.test/api/v1'));
    dio.httpClientAdapter = _RouterAdapter((opts) async {
      seenRequests.add('${opts.method} ${opts.path}');
      if (networkDown) {
        throw DioException(requestOptions: opts, type: DioExceptionType.connectionError);
      }
      final path = opts.path;
      if (path == '/profile') {
        return _jsonBody({
          'id': signedInUser.id,
          'display_name': 'E2E User',
          'domains': ['study'],
          'onboarding_completed': true,
          'preferences': {
            'day_mode': 'normal',
            'minimum_day_minutes': 60,
            'normal_day_minutes': 180,
            'deep_work_day_minutes': 300,
            'preferred_session_minutes': 45,
            'break_minutes': 10,
            'latest_work_time': '22:00',
            'sleep_start': '23:00',
            'sleep_end': '07:00',
          },
          'version': 1,
        });
      }
      if (path == '/goals') {
        return _jsonBody({
          'items': [
            {
              'id': 'g1',
              'title': 'Master Systems Design',
              'status': 'active',
              'priority': 'high',
            },
          ],
        });
      }
      if (path == '/roadmaps') {
        return _jsonBody({'items': []});
      }
      if (path == '/resources' || path == '/weekly-targets' || path == '/calendar-events' || path == '/timetable-imports') {
        return _jsonBody({'items': []});
      }
      if (path == '/tasks') {
        return _jsonBody({
          'items': [
            {
              'id': 't1',
              'goal_id': 'g1',
              'title': 'Read Designing Data-Intensive Apps',
              'original_estimate_minutes': 90,
              'remaining_minutes': 45,
              'actual_minutes': 45,
              'status': 'todo',
              'priority': 'high',
              'version': 1,
            },
          ],
          'synced_at': DateTime.now().toUtc().toIso8601String(),
        });
      }
      if (path == '/tasks/t1') {
        return _jsonBody({
          'id': 't1',
          'goal_id': 'g1',
          'title': 'Read Designing Data-Intensive Apps',
          'original_estimate_minutes': 90,
          'remaining_minutes': 45,
          'actual_minutes': 45,
          'status': 'todo',
          'priority': 'high',
          'version': 1,
        });
      }
      if (path == '/tasks/t1/checklist') {
        return _jsonBody([]);
      }
      if (path == '/tasks/t1/complete') {
        return _jsonBody({}, status: 204);
      }
      if (path == '/focus-sessions/current') {
        return _jsonBody({'error': {'code': 'FOCUS_SESSION_NOT_FOUND'}}, status: 404);
      }
      if (path == '/schedule') {
        return _jsonBody({
          'planning_version': 3,
          'latest_run': {'summary': '1 session planned today'},
          'fixed_occurrences': const [],
          'items': [
            {
              'id': 'b1',
              'task_id': 't1',
              'goal_id': 'g1',
              'kind': 'session',
              'source': 'scheduler',
              'title': 'Read Designing Data-Intensive Apps',
              'start_at': blockStart.toIso8601String(),
              'end_at': blockEnd.toIso8601String(),
              'status': blockStatus,
              'is_locked': false,
              'version': 2,
            },
          ],
          'synced_at': DateTime.now().toUtc().toIso8601String(),
        });
      }
      if (path == '/schedule/changes') {
        return _jsonBody({'items': [], 'summary': null});
      }
      if (path == '/schedule/recompute') {
        return _jsonBody({'job_id': 'j1', 'status': 'succeeded'}, status: 202);
      }
      if (path == '/jobs/j1') {
        return _jsonBody({'id': 'j1', 'status': 'succeeded'});
      }
      if (path == '/integrations') {
        return _jsonBody({
          'items': [
            {
              'provider': 'google_calendar',
              'status': 'connected',
              'external_account_id': 'user@gmail.com',
              'last_sync_at': gcalSynced ? DateTime.now().toUtc().toIso8601String() : null,
            },
          ],
        });
      }
      if (path == '/integrations/google-calendar/sync') {
        gcalSynced = true;
        return _jsonBody({
          'provider': 'google_calendar',
          'status': 'connected',
          'imported_events': 2,
          'deleted_events': 0,
          'rescheduled': false,
          'last_sync_at': DateTime.now().toUtc().toIso8601String(),
        });
      }
      return _jsonBody({'error': {'code': 'NOT_FOUND'}}, status: 404);
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          apiClientProvider.overrideWithValue(dio),
          offlineStoreProvider.overrideWithValue(store),
          authRepositoryProvider.overrideWithValue(FakeAuthRepository(signedInAs: signedInUser)),
        ],
        child: const KaironApp(),
      ),
    );
    Future<void> settleFrames([int count = 8]) async {
      for (var i = 0; i < count; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    await settleFrames();

    final container = ProviderScope.containerOf(tester.element(find.byType(KaironApp)));
    final router = container.read(appRouterProvider);

    // 1. Today screen renders real API schedule + tasks without UI changes.
    router.go(AppRoutes.today);
    await settleFrames();
    expect(find.byType(TodayScreen), findsOneWidget);
    expect(find.textContaining('Read Designing Data-Intensive Apps'), findsAtLeastNWidgets(1));

    // 2. Plan screen renders real API schedule cleanly (Phase 8-9).
    router.go(AppRoutes.plan);
    await settleFrames();
    expect(find.byType(PlanScreen), findsOneWidget);

    // 3. Settings screen renders Phase 10 preferences + Phase 15 Google Calendar connected card.
    router.go(AppRoutes.settings);
    await settleFrames();
    expect(find.byType(SettingsScreen), findsOneWidget);
    final settingsScroll = find.descendant(of: find.byType(SettingsScreen), matching: find.byType(Scrollable)).first;
    await tester.drag(settingsScroll, const Offset(0, -600));
    await settleFrames();
    expect(find.text('Google Calendar'), findsOneWidget);
    await tester.tap(find.text('Google Calendar'));
    await settleFrames();
    expect(find.text('user@gmail.com'), findsOneWidget);

    // 4. Phase 11 offline write queue & replay when connectivity returns (runAsync avoids FakeAsync timer wait).
    await tester.runAsync(() async {
      networkDown = true;
      await container.read(syncControllerProvider.notifier).enqueue(
            operation: 'task.complete',
            method: 'POST',
            path: '/tasks/t1/complete',
            body: const {'actual_minutes': 45},
          );
      expect(container.read(syncControllerProvider).pendingCount, 1);
      networkDown = false;
      await container.read(syncControllerProvider.notifier).flush();
    });
    await settleFrames();
    expect(container.read(syncControllerProvider).pendingCount, 0);
    expect(seenRequests, contains('POST /tasks/t1/complete'));
  });
}
