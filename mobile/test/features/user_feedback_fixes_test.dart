// User-feedback fixes (2026-12-11): roadmap import no longer gives up at ~54 s, failed jobs surface their error,
// "Add roadmap" never dead-ends, and "Import links or bookmarks" works.
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:kairon/core/networking/api_client.dart';
import 'package:kairon/core/networking/job_poller.dart';
import 'package:kairon/core/theme/app_theme.dart';
import 'package:kairon/features/goals/data/goals_repository.dart';
import 'package:kairon/features/onboarding/domain/onboarding_models.dart';
import 'package:kairon/features/onboarding/presentation/controllers/onboarding_controller.dart';
import 'package:kairon/features/onboarding/presentation/screens/resources_screen.dart';
import 'package:kairon/features/onboarding/presentation/screens/roadmap_screen.dart';
import 'package:kairon/features/resources/data/resource_import_repository.dart';
import 'package:kairon/features/roadmaps/data/roadmap_ai_repository.dart';
import 'package:kairon/features/schedule/data/timetable_import_repository.dart';

import '../support/fixture_goals.dart';

typedef _Handler = Future<ResponseBody> Function(RequestOptions options);

class _StubAdapter implements HttpClientAdapter {
  _StubAdapter(this.handler);

  final _Handler handler;
  final requests = <RequestOptions>[];

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) {
    requests.add(options);
    return handler(options);
  }
}

ResponseBody _json(Object data, [int status = 200]) => ResponseBody.fromString(
  jsonEncode(data),
  status,
  headers: {
    Headers.contentTypeHeader: ['application/json'],
  },
);

(Dio, _StubAdapter) _dio(_Handler handler) {
  final dio = Dio(BaseOptions(baseUrl: 'https://api.kairon.test/api/v1'));
  final adapter = _StubAdapter(handler);
  dio.httpClientAdapter = adapter;
  return (dio, adapter);
}

Map<String, Object?> _job(String status, {Map<String, Object?>? result, String? error}) => {
  'id': 'job-1',
  'type': 'roadmap.extract',
  'status': status,
  'result': result,
  'error': error,
};

PickedTimetableFile _pdfFile() =>
    PickedTimetableFile(filename: 'syllabus.pdf', mimeType: 'application/pdf', bytes: Uint8List.fromList(utf8.encode('%PDF')));

void main() {
  group('awaitJobResult', () {
    test('keeps polling a slow job past the old 54 s cap and returns its result', () async {
      var polls = 0;
      final (dio, _) = _dio((o) async {
        polls++;
        return _json(polls < 4 ? _job('running') : _job('succeeded', result: {'proposal_id': 'p-1'}));
      });
      final result = await awaitJobResult(
        dio,
        'job-1',
        timeoutMessage: 'timeout',
        failureMessage: 'failed',
        firstDelay: Duration.zero,
      );
      expect(result, {'proposal_id': 'p-1'});
      expect(polls, 4);
    });

    test('a dead job throws the server error instead of crashing on a null result', () async {
      final (dio, _) = _dio((o) async => _json(_job('dead', error: 'AI service is temporarily busy.')));
      await expectLater(
        awaitJobResult(dio, 'job-1', timeoutMessage: 't', failureMessage: 'f', firstDelay: Duration.zero),
        throwsA(isA<ApiException>().having((e) => e.message, 'message', 'AI service is temporarily busy.')),
      );
    });

    test('a failed job without an error uses the fallback message', () async {
      final (dio, _) = _dio((o) async => _json(_job('failed')));
      await expectLater(
        awaitJobResult(dio, 'job-1', timeoutMessage: 't', failureMessage: 'Could not do it.', firstDelay: Duration.zero),
        throwsA(isA<ApiException>().having((e) => e.message, 'message', 'Could not do it.')),
      );
    });

    test('a job still running when the budget ends throws POLL_TIMEOUT', () async {
      final (dio, _) = _dio((o) async => _json(_job('queued')));
      await expectLater(
        awaitJobResult(
          dio,
          'job-1',
          budget: const Duration(milliseconds: 30),
          timeoutMessage: 'Took too long.',
          failureMessage: 'f',
          firstDelay: const Duration(milliseconds: 10),
        ),
        throwsA(isA<ApiException>().having((e) => e.code, 'code', 'POLL_TIMEOUT')),
      );
    });
  });

  group('ApiRoadmapAiRepository', () {
    test('uploads with a long timeout, waits for the job and loads the proposal', () async {
      var jobPolls = 0;
      final (dio, adapter) = _dio((o) async {
        if (o.path == '/files') return _json({'id': 'file-1'}, 201);
        if (o.path == '/ai/extract-roadmap') return _json({'job_id': 'job-1', 'status': 'queued'}, 202);
        if (o.path == '/jobs/job-1') {
          jobPolls++;
          return _json(jobPolls < 3 ? _job('running') : _job('succeeded', result: {'proposal_id': 'prop-1'}));
        }
        if (o.path == '/ai/proposals/prop-1') {
          return _json({
            'proposal_id': 'prop-1',
            'status': 'pending_confirmation',
            'summary': 'From your syllabus',
            'payload': {
              'title': 'Backend',
              'items': [
                {'ref': 's1', 'title': 'HTTP basics'},
              ],
            },
          });
        }
        return _json({}, 404);
      });
      final proposal = await ApiRoadmapAiRepository(dio).extractRoadmap(goalId: 'g-1', file: _pdfFile());
      expect(proposal.items.single.title, 'HTTP basics');
      final upload = adapter.requests.firstWhere((r) => r.path == '/files');
      expect(upload.sendTimeout, const Duration(minutes: 2));
      expect(upload.receiveTimeout, const Duration(seconds: 60));
      final start = adapter.requests.firstWhere((r) => r.path == '/ai/extract-roadmap');
      expect(start.data, {'goal_id': 'g-1', 'file_id': 'file-1'});
    });

    test('a dead roadmap job shows the server reason', () async {
      final (dio, _) = _dio((o) async {
        if (o.path == '/ai/extract-roadmap') return _json({'job_id': 'job-1', 'status': 'queued'}, 202);
        return _json(_job('dead', error: 'AI service timed out. Try again.'));
      });
      await expectLater(
        ApiRoadmapAiRepository(dio).extractRoadmap(text: 'FastAPI'),
        throwsA(isA<ApiException>().having((e) => e.message, 'message', 'AI service timed out. Try again.')),
      );
    });
  });

  group('ApiResourceImportRepository', () {
    test('pasted links are imported in one request', () async {
      final (dio, adapter) = _dio((o) async {
        return _json({
          'status': 'completed',
          'resources': [
            {'id': 'r1', 'title': 'fastapi.tiangolo.com', 'url': 'https://fastapi.tiangolo.com/', 'type': 'website'},
          ],
          'created_count': 1,
          'linked_count': 0,
        });
      });
      final result = await ApiResourceImportRepository(dio).importText('https://fastapi.tiangolo.com/', goalId: 'g-1');
      expect(result.createdCount, 1);
      expect(result.resources.single.url, 'https://fastapi.tiangolo.com/');
      expect(adapter.requests.single.path, '/resources/import');
      expect(adapter.requests.single.data, {'text': 'https://fastapi.tiangolo.com/', 'goal_id': 'g-1'});
    });

    test('a PDF is uploaded, then read by a background job', () async {
      final (dio, adapter) = _dio((o) async {
        if (o.path == '/files') return _json({'id': 'file-9'}, 201);
        if (o.path == '/resources/import') return _json({'status': 'queued', 'job_id': 'job-1'}, 202);
        return _json(
          _job(
            'succeeded',
            result: {
              'resources': [
                {'id': 'r1', 'title': 'Clean Code', 'url': null, 'type': 'book'},
              ],
              'created_count': 1,
              'linked_count': 0,
            },
          ),
        );
      });
      final result = await ApiResourceImportRepository(dio).importFile(_pdfFile());
      expect(result.resources.single.type, 'book');
      expect(adapter.requests.firstWhere((r) => r.path == '/resources/import').data, {'file_id': 'file-9'});
    });

    test('a 422 "no links" error reaches the user as its message', () async {
      final (dio, _) = _dio((o) async {
        return _json({
          'error': {'code': 'NO_LINKS_FOUND', 'message': 'No links found. Paste full web addresses (https://…).'},
        }, 422);
      });
      await expectLater(
        ApiResourceImportRepository(dio).importText('just words'),
        throwsA(isA<ApiException>().having((e) => e.code, 'code', 'NO_LINKS_FOUND')),
      );
    });
  });

  group('S07 Add roadmap', () {
    Future<void> tapAddRoadmap(WidgetTester tester) async {
      await tester.ensureVisible(find.text('Add roadmap'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add roadmap'));
    }

    Future<void> pumpRoadmap(WidgetTester tester, {RoadmapDraft? roadmap}) async {
      tester.view.physicalSize = const Size(400, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final router = GoRouter(
        initialLocation: '/onboarding/roadmap',
        routes: [
          GoRoute(path: '/onboarding/roadmap', builder: (_, _) => const RoadmapScreen()),
          GoRoute(path: '/onboarding/resources', builder: (_, _) => const Scaffold(body: Text('Resources Step'))),
        ],
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            goalsRepositoryProvider.overrideWithValue(_RecordingGoalsRepository()),
            onboardingControllerProvider.overrideWith(() => _SeededController(roadmap: roadmap)),
          ],
          child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('is never a dead greyed-out button: with no text it explains what to do', (tester) async {
      await pumpRoadmap(tester);
      final button = tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Add roadmap'));
      expect(button.onPressed, isNotNull);

      await tapAddRoadmap(tester);
      await tester.pump();
      expect(find.textContaining('Describe your roadmap first'), findsOneWidget);
      expect(find.text('Resources Step'), findsNothing);
    });

    testWidgets('saves the typed roadmap and moves on', (tester) async {
      await pumpRoadmap(tester);
      await tester.enterText(find.byType(TextField).first, 'HTTP, then FastAPI, then Postgres');
      await tapAddRoadmap(tester);
      await tester.pumpAndSettle();
      expect(find.text('Resources Step'), findsOneWidget);
      expect(_RecordingGoalsRepository.last!.created, ['HTTP, then FastAPI, then Postgres']);
    });

    testWidgets('coming back updates the saved roadmap instead of deleting its AI stages', (tester) async {
      await pumpRoadmap(
        tester,
        roadmap: const RoadmapDraft(description: 'AI stages', goalTitle: 'Master FastAPI', id: 'rm-ai'),
      );
      await tester.enterText(find.byType(TextField).first, 'AI stages, plus deployment');
      await tapAddRoadmap(tester);
      await tester.pumpAndSettle();
      final repo = _RecordingGoalsRepository.last!;
      expect(repo.updated, {'rm-ai': 'AI stages, plus deployment'});
      expect(repo.deleted, isEmpty);
      expect(repo.created, isEmpty);
      expect(find.text('Resources Step'), findsOneWidget);
    });

    testWidgets('an unexpected error re-enables the button instead of leaving it greyed out', (tester) async {
      await pumpRoadmap(tester);
      _RecordingGoalsRepository.last!.failWith = StateError('boom');
      await tester.enterText(find.byType(TextField).first, 'Something');
      await tapAddRoadmap(tester);
      await tester.pumpAndSettle();
      expect(find.text('Couldn’t save your roadmap. Try again.'), findsOneWidget);
      final button = tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Add roadmap'));
      expect(button.onPressed, isNotNull);
    });
  });

  testWidgets('S08 Import links or bookmarks saves every link and lists it', (tester) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final imports = _FakeImportRepo();
    final router = GoRouter(
      initialLocation: '/onboarding/resources',
      routes: [GoRoute(path: '/onboarding/resources', builder: (_, _) => const ResourcesScreen())],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          goalsRepositoryProvider.overrideWithValue(FixtureGoalsRepository()),
          resourceImportRepositoryProvider.overrideWithValue(imports),
          onboardingControllerProvider.overrideWith(() => _SeededController()),
        ],
        child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Import links or bookmarks'));
    await tester.tap(find.text('Import links or bookmarks'));
    await tester.pumpAndSettle();
    expect(find.text('isn’t available yet', findRichText: true), findsNothing);

    final sheetField = find.descendant(of: find.byType(BottomSheet), matching: find.byType(TextField));
    await tester.enterText(sheetField, 'https://fastapi.tiangolo.com/\nhttps://docs.python.org/3/');
    await tester.tap(find.text('Import links'));
    await tester.pumpAndSettle();

    expect(imports.lastText, 'https://fastapi.tiangolo.com/\nhttps://docs.python.org/3/');
    expect(imports.lastGoalId, 'goal-1');
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text('Imported 2 resources (1 already saved).'), findsOneWidget);
    expect(find.text('FastAPI docs'), findsOneWidget);
    expect(find.text('docs.python.org'), findsOneWidget);
  });
}

class _SeededController extends OnboardingController {
  _SeededController({this.roadmap});

  final RoadmapDraft? roadmap;

  @override
  OnboardingDraft build() => OnboardingDraft(
    goals: const [GoalDraft(id: 'goal-1', title: 'Master FastAPI', priority: GoalPriority.high)],
    roadmap: roadmap,
  );
}

/// Goals repository that records roadmap writes (the screen's only server calls).
class _RecordingGoalsRepository extends FixtureGoalsRepository {
  _RecordingGoalsRepository() {
    last = this;
  }

  static _RecordingGoalsRepository? last;

  final created = <String?>[];
  final updated = <String, String?>{};
  final deleted = <String>[];
  Object? failWith;

  @override
  Future<String> createRoadmap({required String goalId, required String title, String? description}) async {
    if (failWith != null) throw failWith!;
    created.add(description);
    return 'rm-new';
  }

  @override
  Future<void> updateRoadmap({required String roadmapId, String? title, String? description}) async {
    if (failWith != null) throw failWith!;
    updated[roadmapId] = description;
  }

  @override
  Future<void> deleteRoadmap(String roadmapId) async => deleted.add(roadmapId);
}

class _FakeImportRepo implements ResourceImportRepository {
  String? lastText;
  String? lastGoalId;

  @override
  Future<ResourceImportResult> importText(String text, {String? goalId}) async {
    lastText = text;
    lastGoalId = goalId;
    return const ResourceImportResult(
      resources: [
        ImportedResource(id: 'r1', title: 'FastAPI docs', type: 'docs', url: 'https://fastapi.tiangolo.com/'),
        ImportedResource(id: 'r2', title: 'docs.python.org', type: 'website', url: 'https://docs.python.org/3/'),
      ],
      createdCount: 1,
      linkedCount: 1,
    );
  }

  @override
  Future<ResourceImportResult> importFile(PickedTimetableFile file, {String? goalId}) => throw UnimplementedError();
}
