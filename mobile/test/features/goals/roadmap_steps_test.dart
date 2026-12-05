import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kairon/features/notifications/data/notifications_repository.dart';
import 'package:kairon/app/app.dart';
import 'package:kairon/core/routing/app_router.dart';
import 'package:kairon/features/auth/data/auth_repository.dart';
import 'package:kairon/features/goals/data/weekly_targets_repository.dart';
import 'package:kairon/features/goals/data/goals_repository.dart';
import 'package:kairon/features/goals/domain/goal_models.dart';
import 'package:kairon/features/onboarding/domain/onboarding_models.dart';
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
  test('normalizeSteps marks the first open step current and skips done/skipped ones', () {
    RoadmapStep step(String id, StepStatus s) => RoadmapStep(
      id: id,
      number: 1,
      title: id,
      description: '',
      status: s,
      estimated: Duration.zero,
      logged: Duration.zero,
    );
    final steps = normalizeSteps([
      step('a', StepStatus.completed),
      step('b', StepStatus.skipped),
      step('c', StepStatus.upcoming),
      step('d', StepStatus.current),
    ]);
    expect(
      [for (final s in steps) s.status],
      [StepStatus.completed, StepStatus.skipped, StepStatus.current, StepStatus.upcoming],
    );
  });

  testWidgets('add a step with the sheet, skip it, then delete it after confirming', (tester) async {
    await tester.binding.setSurfaceSize(const Size(412, 915));
    final goals = FixtureGoalsRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          notificationsRepositoryProvider.overrideWithValue(FakeNotificationsRepository()),
          planRepositoryProvider.overrideWithValue(FixturePlanRepository(stageDelay: Duration.zero)),
          goalsRepositoryProvider.overrideWithValue(goals),
          weeklyTargetsRepositoryProvider.overrideWithValue(FakeWeeklyTargetsRepository()),
          authRepositoryProvider.overrideWithValue(FakeAuthRepository(signedInAs: signedInUser)),
          profileRepositoryProvider.overrideWithValue(FakeProfileRepository(onboardingCompleted: true)),
        ],
        child: const KaironApp(),
      ),
    );
    await tester.pumpAndSettle();
    ProviderScope.containerOf(
      tester.element(find.byType(KaironApp)),
    ).read(appRouterProvider).go(AppRoutes.goalDetailPath('goal-python-ml'));
    await tester.pumpAndSettle();

    await tapText(tester, 'Add step');
    final save = find.widgetWithText(FilledButton, 'Add step');
    expect(tester.widget<FilledButton>(save).onPressed, isNull); // title required
    await tester.enterText(find.byType(TextField).first, 'Deploy the model API');
    await tester.pump();
    await tapText(tester, '1h 30m');
    await tester.tap(save);
    await tester.pumpAndSettle();
    final added = (await goals.fetchGoals()).first.steps.last;
    expect((added.title, added.estimated), ('Deploy the model API', const Duration(minutes: 90)));

    // Step detail: skip, then delete behind a confirm dialog.
    ProviderScope.containerOf(
      tester.element(find.byType(KaironApp)),
    ).read(appRouterProvider).push(AppRoutes.stepDetailPath('goal-python-ml', added.id));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('More options').last);
    await tester.pumpAndSettle();
    await tapText(tester, 'Skip step');
    expect((await goals.fetchGoals()).first.steps.last.status, StepStatus.skipped);

    await tester.tap(find.byTooltip('More options').last);
    await tester.pumpAndSettle();
    await tapText(tester, 'Delete step');
    expect(find.text('Delete this step?'), findsOneWidget);
    await tapText(tester, 'Delete step'); // the dialog's destructive action
    expect((await goals.fetchGoals()).first.steps.where((s) => s.id == added.id), isEmpty);
    expect(find.text('Roadmap Steps'), findsOneWidget); // back on the roadmap

    // Add link: unsafe schemes are refused before saving; a bare host becomes https.
    await tester.scrollUntilVisible(find.text('Add link'), 300, scrollable: find.byType(Scrollable).first);
    await tapText(tester, 'Add link');
    final addLink = find.widgetWithText(FilledButton, 'Add link');
    await tester.enterText(find.byType(TextField).first, 'javascript:alert(1)');
    await tester.pump();
    expect(find.textContaining('starts with http'), findsOneWidget);
    expect(tester.widget<FilledButton>(addLink).onPressed, isNull);
    await tester.enterText(find.byType(TextField).first, 'go.dev/tour');
    await tester.pump();
    await tapText(tester, 'Docs');
    await tester.tap(addLink);
    await tester.pumpAndSettle();
    final link = goals.resources.values.single;
    expect((link.url, link.type, link.goalId), ('https://go.dev/tour', ResourceType.docs, 'goal-python-ml'));
    expect(find.text('go.dev'), findsOneWidget);
  });
}
