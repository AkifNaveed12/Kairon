import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kairon/core/theme/app_theme.dart';
import 'package:kairon/features/auth/data/auth_repository.dart';
import 'package:kairon/features/plan/data/plan_repository.dart';
import 'package:kairon/features/plan/domain/plan_models.dart';
import 'package:kairon/features/plan/presentation/screens/timetable_chart_screen.dart';
import 'package:kairon/features/profile/data/profile_repository.dart';

import '../../support/fakes.dart';
import '../../support/fixture_plan.dart';

ScheduleBlock _block(DateTime start, int minutes, {BlockKind kind = BlockKind.session}) => ScheduleBlock(
  id: 'b-${start.toIso8601String()}',
  title: 'FastAPI',
  kind: kind,
  start: start,
  end: start.add(Duration(minutes: minutes)),
);

void main() {
  test('late-night work belongs to the evening before, measured from wake-up', () {
    final wake = 7 * 60 + 30;
    final rows = layoutBars([
      _block(DateTime(2026, 12, 14, 16, 30), 60), // Mon after classes
      _block(DateTime(2026, 12, 15, 0, 30), 60), // Tue 00:30 → still Monday's evening
    ], wakeMinutes: wake);
    final monday = rows[DateTime(2026, 12, 14)]!;
    expect(monday.map((b) => (b.startMin, b.endMin)), [(540, 600), (1020, 1080)]);
    expect(rows.containsKey(DateTime(2026, 12, 15)), isFalse);
  });

  testWidgets('Timetable shows the week, filters layers, switches to month and opens a block', (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(FakeAuthRepository(signedInAs: signedInUser)),
          planRepositoryProvider.overrideWithValue(FixturePlanRepository(stageDelay: Duration.zero)),
          profileRepositoryProvider.overrideWithValue(FakeProfileRepository(onboardingCompleted: true)),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const TimetableChartScreen(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.3)),
            child: child!,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('planned'), findsOneWidget);
    expect(find.text('Sleep'), findsWidgets);
    final barsBefore = find.byType(InkWell).evaluate().length;

    await tester.tap(find.bySemanticsLabel('Hide sessions'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Show sessions'), findsOneWidget);
    expect(find.byType(InkWell).evaluate().length, lessThan(barsBefore));
    await tester.tap(find.bySemanticsLabel('Show sessions'));
    await tester.pumpAndSettle();

    final bar = find.bySemanticsLabel(RegExp(r', Planned$|, In progress$'));
    expect(bar, findsWidgets);
    await tester.ensureVisible(bar.first);
    await tester.pumpAndSettle();
    await tester.tap(bar.first);
    await tester.pumpAndSettle();
    expect(find.text('Open task'), findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Month'));
    await tester.pumpAndSettle();
    expect(find.text('Previous month'), findsNothing); // tooltips aren't text, but the label is
    expect(find.byTooltip('Previous month'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
