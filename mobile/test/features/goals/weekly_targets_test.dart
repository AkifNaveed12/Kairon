import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kairon/features/notifications/data/notifications_repository.dart';
import 'package:kairon/app/app.dart';
import 'package:kairon/core/routing/app_router.dart';
import 'package:kairon/core/utilities/date_time_utils.dart';
import 'package:kairon/features/auth/data/auth_repository.dart';
import 'package:kairon/features/goals/data/goals_repository.dart';
import 'package:kairon/features/goals/data/weekly_targets_repository.dart';
import 'package:kairon/features/plan/data/plan_repository.dart';
import 'package:kairon/features/profile/data/profile_repository.dart';

import '../../support/fakes.dart';
import '../../support/fixture_goals.dart';
import '../../support/fixture_plan.dart';

Future<void> tapText(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text).last);
  await tester.tap(find.text(text).last);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('set a weekly target on S15, edit it, and see it on S21', (tester) async {
    await tester.binding.setSurfaceSize(const Size(412, 915));
    final targets = FakeWeeklyTargetsRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          notificationsRepositoryProvider.overrideWithValue(FakeNotificationsRepository()),
          planRepositoryProvider.overrideWithValue(FixturePlanRepository(stageDelay: Duration.zero)),
          goalsRepositoryProvider.overrideWithValue(FixtureGoalsRepository()),
          weeklyTargetsRepositoryProvider.overrideWithValue(targets),
          authRepositoryProvider.overrideWithValue(FakeAuthRepository(signedInAs: signedInUser)),
          profileRepositoryProvider.overrideWithValue(FakeProfileRepository(onboardingCompleted: true)),
        ],
        child: const KaironApp(),
      ),
    );
    await tester.pumpAndSettle();
    final router = ProviderScope.containerOf(tester.element(find.byType(KaironApp))).read(appRouterProvider);
    router.go(AppRoutes.goalDetailPath('goal-python-ml'));
    await tester.pumpAndSettle();

    expect(find.text('No weekly target yet'), findsOneWidget);
    await tapText(tester, 'Set target');
    final save = find.widgetWithText(FilledButton, 'Set target');
    expect(tester.widget<FilledButton>(save).onPressed, isNull); // value required
    await tester.enterText(find.byType(TextField), '3');
    await tester.pump();
    await tester.tap(save);
    await tester.pumpAndSettle();
    final saved = targets.targets.single;
    expect((saved.goalId, saved.metric, saved.targetValue), ('goal-python-ml', TargetMetric.items, 3));
    expect(saved.weekStart, startOfWeek(DateTime.now()));
    expect(find.text('This week: 0 of 3 steps'), findsOneWidget);

    await tapText(tester, 'Edit');
    expect(find.text('Minutes'), findsNothing); // a saved target keeps its metric
    await tester.enterText(find.byType(TextField), '4');
    await tester.pump();
    await tapText(tester, 'Save target');
    expect(find.text('This week: 0 of 4 steps'), findsOneWidget);

    router.go(AppRoutes.plan);
    await tester.pumpAndSettle();
    expect(find.text('Weekly targets'), findsOneWidget);
    expect(find.text('0 of 1 met'), findsOneWidget);
  });
}
