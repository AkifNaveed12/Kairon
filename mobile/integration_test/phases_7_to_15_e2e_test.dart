import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kairon/core/networking/api_client.dart';
import 'package:kairon/core/storage/offline_store.dart';
import 'package:kairon/core/sync/sync_controller.dart';
import 'package:kairon/features/auth/data/auth_repository.dart';
import 'package:kairon/features/focus_session/data/focus_repository.dart';
import 'package:kairon/features/plan/data/plan_repository.dart';
import 'package:kairon/features/profile/data/profile_repository.dart';
import 'package:kairon/features/roadmaps/data/roadmap_ai_repository.dart';
import 'package:kairon/features/schedule/data/timetable_import_repository.dart';
import 'package:kairon/features/tasks/data/task_repository.dart';
import 'package:kairon/features/voice/data/voice_repository.dart';

import '../test/support/fakes.dart';

class _InMemoryApiAdapter implements HttpClientAdapter {
  _InMemoryApiAdapter(this.handler);
  final Future<ResponseBody> Function(RequestOptions options) handler;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) => handler(options);
}

ResponseBody _okJson(Object payload, {int status = 200}) => ResponseBody.fromString(
  jsonEncode(payload),
  status,
  headers: const {
    'content-type': ['application/json'],
  },
);

void main() {
  test('E2E integration: full Phases 7-15 backend repository flow & offline-to-online sync', () async {
    final store = MemoryOfflineStore();
    final requests = <String>[];
    var offline = false;

    final dio = Dio(BaseOptions(baseUrl: 'https://api.kairon.test/api/v1'));
    dio.httpClientAdapter = _InMemoryApiAdapter((opts) async {
      requests.add('${opts.method} ${opts.path}');
      if (offline) {
        throw DioException(requestOptions: opts, type: DioExceptionType.connectionTimeout);
      }
      return switch ((opts.method, opts.path)) {
        ('GET', '/profile') => _okJson({
          'id': signedInUser.id,
          'display_name': 'E2E User',
          'domains': ['study'],
          'onboarding_completed': true,
          'preferences': const PlanningPreferences().toJson(),
          'version': 1,
        }),
        ('POST', '/ai/voice/parse') => _okJson({
          'proposal_id': 'vp1',
          'summary': 'Create Distributed Systems roadmap',
          'confidence': 0.9,
          'needs_clarification': false,
          'intent_type': 'roadmap_draft',
          'payload': {'title': 'Distributed Systems', 'description': 'MIT 6.824'},
          'status': 'pending_confirmation',
        }),
        ('POST', '/ai/proposals/vp1/confirm') => _okJson({'entity_id': 'rm-v1', 'applied': true}),
        ('POST', '/timetable/import') => _okJson({
          'import_id': 'ti1',
          'status': 'succeeded',
          'events': const [],
        }, status: 201),
        ('POST', '/ai/extract-roadmap') => _okJson({'job_id': 'rj1', 'status': 'succeeded'}, status: 202),
        ('GET', '/jobs/rj1') => _okJson({
          'id': 'rj1',
          'status': 'succeeded',
          'result': {'proposal_id': 'rp1'},
        }),
        ('GET', '/ai/proposals/rp1') => _okJson({
          'proposal_id': 'rp1',
          'summary': '4-step backend track',
          'confidence': 0.91,
          'status': 'pending_confirmation',
          'payload': {
            'needs_clarification': false,
            'title': 'Backend Engineering',
            'items': [
              {'ref': 's1', 'title': 'Core APIs', 'estimated_minutes': 90},
            ],
            'resources': const [],
          },
        }),
        ('POST', '/ai/proposals/rp1/confirm') => _okJson({
          'entity_id': 'r2',
          'applied': {
            'roadmap_id': 'r2',
            'goal_id': 'g1',
            'title': 'Backend Engineering',
            'description': '',
            'created_items': 1,
          },
        }),
        ('POST', '/tasks') => _okJson({
          'id': 't1',
          'title': 'Implement Raft Consensus',
          'original_estimate_minutes': 60,
          'remaining_minutes': 60,
          'actual_minutes': 0,
          'status': 'todo',
          'priority': 'high',
          'version': 1,
        }, status: 201),
        ('POST', '/focus-sessions') => _okJson({
          'id': 'fs1',
          'task_id': 't1',
          'status': 'active',
          'planned_minutes': 25,
          'actual_minutes': 0,
          'paused_total_seconds': 0,
          'started_at': '2026-12-05T10:00:00Z',
        }, status: 201),
        ('POST', '/focus-sessions/fs1/finish') => _okJson({
          'session': {
            'id': 'fs1',
            'task_id': 't1',
            'status': 'finished',
            'planned_minutes': 25,
            'actual_minutes': 25,
            'started_at': '2026-12-05T10:00:00Z',
            'finished_at': '2026-12-05T10:25:00Z',
          },
          'progress': {'actual_minutes': 25, 'planned_minutes': 25, 'remaining_minutes': 35},
        }),
        ('POST', '/tasks/t1/complete') => _okJson({}, status: 204),
        ('POST', '/schedule/reschedule') => _okJson({'job_id': 'sj1', 'status': 'succeeded'}, status: 202),
        ('GET', '/jobs/sj1') => _okJson({'id': 'sj1', 'status': 'succeeded'}),
        ('GET', '/schedule') => _okJson({'planning_version': 4, 'items': const [], 'fixed_occurrences': const []}),
        ('GET', '/goals') => _okJson({'items': const []}),
        ('GET', '/tasks') => _okJson({'items': const [], 'synced_at': '2026-12-05T11:00:00Z'}),
        ('GET', '/schedule/changes') => _okJson({'items': const []}),
        _ => _okJson({'error': {'code': 'NOT_FOUND'}}, status: 404),
      };
    });

    final container = ProviderContainer(
      overrides: [
        apiClientProvider.overrideWithValue(dio),
        offlineStoreProvider.overrideWithValue(store),
        authRepositoryProvider.overrideWithValue(FakeAuthRepository(signedInAs: signedInUser)),
      ],
    );
    addTearDown(container.dispose);

    // Ensure sync controller binds to signedInUser cleanly before offline queue ops.
    container.read(authControllerProvider);
    container.read(syncControllerProvider);
    await Future<void>.delayed(Duration.zero);

    // Phase 12 Voice proposal -> confirm
    final voiceRepo = container.read(voiceRepositoryProvider);
    final voiceDraft = await voiceRepo.parseTranscript('Create Distributed Systems roadmap');
    await voiceRepo.confirmProposal(voiceDraft.proposalId, title: voiceDraft.title);
    expect(requests, contains('POST /ai/proposals/vp1/confirm'));

    // Phase 13 Timetable import -> succeeded
    final timetableRepo = container.read(timetableImportRepositoryProvider);
    final tt = await timetableRepo.uploadAndExtract(
      PickedTimetableFile(
        bytes: Uint8List.fromList([0x89, 0x50, 0x4E, 0x47]),
        filename: 'classes.png',
        mimeType: 'image/png',
      ),
    );
    expect(tt.status, 'succeeded');

    // Phase 14 AI roadmap extract -> proposal -> confirm
    final roadmapRepo = container.read(roadmapAiRepositoryProvider);
    final draft = await roadmapRepo.extractRoadmap(goalId: 'g1', text: 'Backend Engineering');
    final confirmedRoadmap = await roadmapRepo.confirmProposal(
      proposalId: draft.proposalId,
      title: draft.title,
      selectedRefs: const ['s1'],
    );
    expect(confirmedRoadmap.roadmapId, 'r2');

    // Phase 7-9 Task -> Focus -> Offline completion -> Sync flush -> Reschedule
    final taskRepo = container.read(taskRepositoryProvider);
    final task = await taskRepo.createTask(title: 'Implement Raft Consensus', estimateMinutes: 60);
    final focusRepo = container.read(focusRepositoryProvider);
    final activeFocus = await focusRepo.startSession(taskId: task.id, plannedMinutes: 25);
    final doneFocus = await focusRepo.finishSession(activeFocus.id, actualMinutes: 25, note: 'Done chapter');
    expect(doneFocus.actualMinutes, 25);

    offline = true;
    await taskRepo.setCompleted(task.id, completed: true, actualMinutes: 25);
    expect(container.read(syncControllerProvider).pendingCount, 1);

    offline = false;
    await container.read(syncControllerProvider.notifier).flush();
    expect(container.read(syncControllerProvider).pendingCount, 0);

    final planRepo = container.read(planRepositoryProvider);
    await planRepo.reschedule(reason: 'manual');
    final week = await planRepo.week(DateTime.now());
    expect(week.days.length, 7);
    expect(requests, contains('POST /tasks/t1/complete'));

    // Clearing offline store on sign-out wipes queued mutations and cache cleanly.
    await container.read(syncControllerProvider.notifier).clearAll();
    expect(await store.listMutations(signedInUser.id), isEmpty);
  });
}
