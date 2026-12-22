// "Update my plan" after sign-up: goals load with description-only roadmaps, a new timetable replaces the old one,
// and routines/classes can be edited in place (2026-12-12 feedback).
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:kairon/core/theme/app_theme.dart';
import 'package:kairon/features/auth/data/auth_repository.dart';
import 'package:kairon/features/goals/data/goals_repository.dart';
import 'package:kairon/features/onboarding/presentation/screens/timetable_screen.dart';
import 'package:kairon/features/plan/data/plan_repository.dart';
import 'package:kairon/features/profile/data/profile_repository.dart';
import 'package:kairon/features/schedule/data/calendar_repository.dart';
import 'package:kairon/features/schedule/data/timetable_import_repository.dart';
import 'package:kairon/features/settings/data/integrations_repository.dart';
import 'package:kairon/features/settings/presentation/screens/settings_screen.dart';

import '../support/fakes.dart';
import '../support/fixture_goals.dart';
import '../support/fixture_plan.dart';

class _StubAdapter implements HttpClientAdapter {
  _StubAdapter(this.handler);

  final Future<ResponseBody> Function(RequestOptions options) handler;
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

(Dio, _StubAdapter) _dio(Future<ResponseBody> Function(RequestOptions o) handler) {
  final dio = Dio(BaseOptions(baseUrl: 'https://api.kairon.test/api/v1'));
  final adapter = _StubAdapter(handler);
  dio.httpClientAdapter = adapter;
  return (dio, adapter);
}

PickedTimetableFile _png() =>
    PickedTimetableFile(filename: 'week.png', mimeType: 'image/png', bytes: Uint8List.fromList([0x89, 0x50, 1, 2]));

class _FilePicker implements TimetableFilePicker {
  @override
  Future<PickedTimetableFile?> pick() async => _png();
}

class _RecordingTimetableRepo implements TimetableImportRepository {
  bool? uploadReplace;
  bool? confirmReplace;

  @override
  Future<TimetableImportResult> uploadAndExtract(PickedTimetableFile file, {bool replacePrevious = false}) async {
    uploadReplace = replacePrevious;
    return const TimetableImportResult(
      importId: 'imp-new',
      status: 'review_required',
      events: [
        ExtractedClassItem(id: 'e1', title: 'Compilers', weekday: 2, startTime: '09:00', endTime: '10:30'),
      ],
    );
  }

  @override
  Future<void> confirm(String importId, List<ExtractedClassItem> selected, {bool replacePrevious = false}) async =>
      confirmReplace = replacePrevious;

  @override
  Future<void> reject(String importId) async {}
}

Future<void> _pumpTimetable(
  WidgetTester tester,
  String location, {
  required FakeCalendarRepository calendar,
  required TimetableImportRepository imports,
}) async {
  tester.view.physicalSize = const Size(400, 900);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final router = GoRouter(
    initialLocation: location,
    routes: [GoRoute(path: '/onboarding/timetable', builder: (_, _) => const TimetableScreen())],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        calendarRepositoryProvider.overrideWithValue(calendar),
        timetableImportRepositoryProvider.overrideWithValue(imports),
        timetableFilePickerProvider.overrideWithValue(_FilePicker()),
      ],
      child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _importOne(WidgetTester tester) async {
  await tester.tap(find.widgetWithText(FilledButton, 'Import timetable'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Choose file'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Add 1 class'));
  await tester.pumpAndSettle();
}

void main() {
  test('goals load when a roadmap was saved from a description alone (no steps)', () async {
    final (dio, _) = _dio((o) async {
      final page = {'page': 1, 'limit': 100, 'total': 1, 'has_next': false};
      return switch (o.path) {
        '/goals' => _json({
          'items': [
            {'id': 'g1', 'title': 'Master FastAPI', 'status': 'active', 'priority': 'normal'},
          ],
          ...page,
        }),
        '/roadmaps' => _json({
          'items': [
            {'id': 'rm1', 'goal_id': 'g1', 'title': 'FastAPI', 'description': 'HTTP, then FastAPI'},
          ],
          ...page,
        }),
        '/resources' || '/tasks' => _json({'items': [], ...page}),
        '/roadmaps/items' => _json([]), // the roadmap has no steps yet
        _ => _json({}, 404),
      };
    });
    final goals = await ApiGoalsRepository(dio).fetchGoals();
    expect(goals.single.title, 'Master FastAPI');
    expect(goals.single.roadmapId, 'rm1');
    expect(goals.single.steps, isEmpty);
    expect(goals.single.percent, 0);
  });

  test('a replacing import sends the flag on upload and on confirm; onboarding sends neither', () async {
    final (dio, adapter) = _dio((o) async {
      if (o.path == '/timetable/import') {
        return _json({'import_id': 'imp-1', 'status': 'review_required', 'events': [], 'errors': []});
      }
      return _json({}, 200);
    });
    final repo = ApiTimetableImportRepository(dio);
    const item = ExtractedClassItem(id: 'e1', title: 'Compilers', weekday: 2, startTime: '09:00', endTime: '10:30');

    await repo.uploadAndExtract(_png(), replacePrevious: true);
    await repo.confirm('imp-1', const [item], replacePrevious: true);
    final upload = adapter.requests[0].data as FormData;
    expect(Map.fromEntries(upload.fields), {'replace': 'true'});
    expect((adapter.requests[1].data as Map)['replace_previous'], isTrue);

    adapter.requests.clear();
    await repo.uploadAndExtract(_png());
    await repo.confirm('imp-1', const [item]);
    expect((adapter.requests[0].data as FormData).fields, isEmpty);
    expect((adapter.requests[1].data as Map).containsKey('replace_previous'), isFalse);
  });

  testWidgets('Update my plan → Timetable: a new upload replaces the current classes', (tester) async {
    final imports = _RecordingTimetableRepo();
    await _pumpTimetable(
      tester,
      '/onboarding/timetable?edit=1&replace=1',
      calendar: FakeCalendarRepository(),
      imports: imports,
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Import timetable'));
    await tester.pumpAndSettle();
    expect(find.text('When you confirm, this timetable replaces your current classes. Routines stay.'), findsOneWidget);
    await tester.tap(find.text('Choose file'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add 1 class'));
    await tester.pumpAndSettle();
    expect(imports.uploadReplace, isTrue);
    expect(imports.confirmReplace, isTrue);
  });

  testWidgets('onboarding timetable import keeps adding, as before', (tester) async {
    final imports = _RecordingTimetableRepo();
    await _pumpTimetable(tester, '/onboarding/timetable', calendar: FakeCalendarRepository(), imports: imports);
    await _importOne(tester);
    expect(imports.uploadReplace, isFalse);
    expect(imports.confirmReplace, isFalse);
  });

  testWidgets('tapping a commitment edits it in place (e.g. dinner moves to 21:00)', (tester) async {
    final calendar = FakeCalendarRepository();
    final start = DateTime.now().add(const Duration(days: 1));
    await calendar.create(
      title: 'Dinner',
      startAt: DateTime(start.year, start.month, start.day, 20),
      endAt: DateTime(start.year, start.month, start.day, 20, 30),
      weekdays: const [1, 2, 3, 4, 5, 6, 7],
    );
    await _pumpTimetable(
      tester,
      '/onboarding/timetable?edit=1&replace=1',
      calendar: calendar,
      imports: _RecordingTimetableRepo(),
    );

    await tester.tap(find.text('Dinner'));
    await tester.pumpAndSettle();
    expect(find.text('Edit commitment'), findsOneWidget);
    expect(find.text('20:00'), findsOneWidget); // pre-filled from the saved commitment
    await tester.enterText(find.widgetWithText(TextField, 'Dinner'), 'Family dinner');
    await tester.ensureVisible(find.text('Save changes'));
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();

    final saved = calendar.items.single;
    expect(saved.id, 'c0'); // same commitment, updated, not a second one
    expect(saved.title, 'Family dinner');
    expect(saved.weekdays, [1, 2, 3, 4, 5, 6, 7]);
    expect(saved.startAt.hour, 20);
    expect(find.text('Family dinner'), findsOneWidget);
  });

  testWidgets('Settings has an "Update my plan" section', (tester) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(FakeAuthRepository(signedInAs: signedInUser)),
          profileRepositoryProvider.overrideWithValue(FakeProfileRepository(onboardingCompleted: true)),
          goalsRepositoryProvider.overrideWithValue(FixtureGoalsRepository()),
          planRepositoryProvider.overrideWithValue(FixturePlanRepository(stageDelay: Duration.zero)),
          integrationsRepositoryProvider.overrideWithValue(FakeIntegrationsRepository()),
        ],
        child: MaterialApp(theme: AppTheme.light, home: const SettingsScreen()),
      ),
    );
    await tester.pumpAndSettle();
    for (final row in ['Update my plan', 'Timetable', 'Daily routines & sleep', 'Goals & roadmaps', 'Rebuild my plan']) {
      await tester.scrollUntilVisible(find.text(row), 200, scrollable: find.byType(Scrollable).first);
      expect(find.text(row), findsOneWidget);
    }
    await tester.ensureVisible(find.text('Rebuild my plan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rebuild my plan'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Re-plans all upcoming sessions'), findsOneWidget);
  });
}
