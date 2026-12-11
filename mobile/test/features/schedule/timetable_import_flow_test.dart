import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:kairon/core/theme/app_theme.dart';
import 'package:kairon/features/onboarding/presentation/screens/timetable_screen.dart';
import 'package:kairon/features/schedule/data/calendar_repository.dart';
import 'package:kairon/features/schedule/data/timetable_import_repository.dart';

import '../../support/fakes.dart';

class _FakeFilePicker implements TimetableFilePicker {
  @override
  Future<PickedTimetableFile?> pick() async => PickedTimetableFile(
    filename: 'fall.png',
    mimeType: 'image/png',
    bytes: Uint8List.fromList([0x89, 0x50, 0x4e, 0x47, 1, 2, 3]),
  );
}

class _FakeTimetableRepo implements TimetableImportRepository {
  List<ExtractedClassItem> lastConfirmed = const [];
  bool rejected = false;

  @override
  Future<TimetableImportResult> uploadAndExtract(PickedTimetableFile file, {bool replacePrevious = false}) async =>
      const TimetableImportResult(
    importId: 'imp-1',
    status: 'review_required',
    events: [
      ExtractedClassItem(
        id: 'e1',
        title: 'Operating Systems',
        weekday: 1,
        startTime: '09:30',
        endTime: '11:00',
        location: 'Room 301',
        conflicts: ["Overlaps existing 'Existing Standup'."],
        selected: false,
      ),
      ExtractedClassItem(
        id: 'e2',
        title: 'Algorithms Lab',
        weekday: 3,
        startTime: '14:00',
        endTime: '16:00',
        location: 'Lab B',
        selected: true,
      ),
    ],
  );

  @override
  Future<void> confirm(String importId, List<ExtractedClassItem> selected, {bool replacePrevious = false}) async {
    lastConfirmed = selected;
  }

  @override
  Future<void> reject(String importId) async {
    rejected = true;
  }
}

void main() {
  testWidgets('S05 Timetable import reviews conflicts, confirms selected class & supports reject at 360dp @ 1.3x', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(360, 780));
    final fakeRepo = _FakeTimetableRepo();
    final fakeCal = FakeCalendarRepository();
    final router = GoRouter(
      initialLocation: '/s05',
      routes: [
        GoRoute(path: '/s05', builder: (_, _) => const TimetableScreen()),
        GoRoute(path: '/onboarding/goals', builder: (_, _) => const Scaffold(body: Text('Goals'))),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          calendarRepositoryProvider.overrideWithValue(fakeCal),
          timetableFilePickerProvider.overrideWithValue(_FakeFilePicker()),
          timetableImportRepositoryProvider.overrideWithValue(fakeRepo),
        ],
        child: MaterialApp.router(
          theme: AppTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.3)),
            child: child!,
          ),
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(FilledButton, 'Import timetable'));
    await tester.pumpAndSettle();
    expect(find.text('Choose file'), findsOneWidget);

    await tester.tap(find.text('Choose file'));
    await tester.pumpAndSettle();

    expect(find.text('Found 2 classes'), findsOneWidget);
    expect(find.text("Overlaps existing 'Existing Standup'."), findsOneWidget);
    // Conflicted class defaults unchecked, clean class defaults checked -> "Add 1 class".
    expect(find.text('Add 1 class'), findsOneWidget);

    await tester.tap(find.text('Add 1 class'));
    await tester.pumpAndSettle();

    expect(fakeRepo.lastConfirmed.single.title, 'Algorithms Lab');
    expect(tester.takeException(), isNull);

    // Reopen & test discard (reject).
    await tester.tap(find.widgetWithText(FilledButton, 'Import timetable'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choose file'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();
    expect(fakeRepo.rejected, isTrue);
  });
}
