import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kairon/features/notifications/data/notifications_repository.dart';
import 'package:kairon/app/app.dart';
import 'package:kairon/core/routing/app_router.dart';
import 'package:kairon/features/auth/data/auth_repository.dart';
import 'package:kairon/features/focus_session/data/focus_repository.dart';
import 'package:kairon/features/focus_session/presentation/screens/focus_mode_screen.dart';
import 'package:kairon/features/focus_session/presentation/screens/session_summary_screen.dart';
import 'package:kairon/features/goals/data/goals_repository.dart';
import 'package:kairon/features/goals/data/weekly_targets_repository.dart';
import 'package:kairon/features/goals/presentation/screens/step_detail_screen.dart';
import 'package:kairon/features/plan/data/plan_repository.dart';
import 'package:kairon/features/profile/data/profile_repository.dart';
import 'package:kairon/features/settings/data/integrations_repository.dart';
import 'package:kairon/features/tasks/data/task_repository.dart';
import 'package:kairon/features/tasks/presentation/screens/task_detail_screen.dart';
import 'package:kairon/shared/widgets/checklist_item_card.dart';

import '../../support/fakes.dart';
import '../../support/fixture_goals.dart';
import '../../support/fixture_plan.dart';
import '../../support/fixture_tasks.dart';

Future<void> scrollAndTap<T extends Widget>(WidgetTester tester, Finder finder, {double delta = 250}) async {
  final scrollable = find.descendant(of: find.byType(T), matching: find.byType(Scrollable)).first;
  await tester.scrollUntilVisible(finder, delta, scrollable: scrollable);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('S16 step task, S17 checklist & note, S18 focus session, S19 summary note persistence', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(412, 915));
    final tasksRepo = FixtureTaskRepository();
    final focusRepo = FixtureFocusRepository(tasksRepo);
    final integrations = FakeIntegrationsRepository()
      ..github = const IntegrationStatusItem(provider: 'github', status: 'connected')
      ..githubActivity = GitHubActivity(
        commitCount: 2,
        repos: const ['octo/kairon'],
        recent: [GitHubCommitItem(repo: 'octo/kairon', message: 'Add AVL rotate', occurredAt: DateTime.now())],
      );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          notificationsRepositoryProvider.overrideWithValue(FakeNotificationsRepository()),
          planRepositoryProvider.overrideWithValue(FixturePlanRepository(stageDelay: Duration.zero)),
          goalsRepositoryProvider.overrideWithValue(FixtureGoalsRepository()),
          weeklyTargetsRepositoryProvider.overrideWithValue(FakeWeeklyTargetsRepository()),
          taskRepositoryProvider.overrideWithValue(tasksRepo),
          focusRepositoryProvider.overrideWithValue(focusRepo),
          integrationsRepositoryProvider.overrideWithValue(integrations),
          authRepositoryProvider.overrideWithValue(FakeAuthRepository(signedInAs: signedInUser)),
          profileRepositoryProvider.overrideWithValue(FakeProfileRepository(onboardingCompleted: true)),
        ],
        child: const KaironApp(),
      ),
    );
    await tester.pumpAndSettle();

    final router = ProviderScope.containerOf(tester.element(find.byType(KaironApp))).read(appRouterProvider);

    // S16 Step detail: add a new task to the step and verify count updates.
    router.go(AppRoutes.stepDetailPath('goal-python-ml', 'step-02'));
    await tester.pumpAndSettle();
    expect(find.text('3 of 6 tasks (50%)'), findsOneWidget);
    await scrollAndTap<StepDetailScreen>(tester, find.text('Add task'));
    await tester.enterText(find.byType(TextField), 'Benchmark iterative delete');
    await tester.tap(find.widgetWithText(FilledButton, 'Add task'));
    await tester.pumpAndSettle();
    expect(find.text('Benchmark iterative delete'), findsOneWidget);
    final stepScroll = find.descendant(of: find.byType(StepDetailScreen), matching: find.byType(Scrollable)).first;
    await tester.scrollUntilVisible(find.text('3 of 7 tasks (43%)'), -200, scrollable: stepScroll);
    expect(find.text('3 of 7 tasks (43%)'), findsOneWidget);

    // Navigate into S17 Task detail, add checklist item, and toggle it.
    await scrollAndTap<StepDetailScreen>(
      tester,
      find.descendant(of: find.byType(ChecklistItemCard), matching: find.text('Delete node operation & edge cases')),
    );
    expect(find.byType(TaskDetailScreen), findsOneWidget);
    await scrollAndTap<TaskDetailScreen>(tester, find.text('Add item'));
    await tester.enterText(find.byType(TextField), 'Verify null parent edge');
    await tester.tap(find.widgetWithText(FilledButton, 'Add item'));
    await tester.pumpAndSettle();
    expect(find.text('Verify null parent edge'), findsOneWidget);

    // Start focus mode -> creates server session and opens S18.
    await scrollAndTap<TaskDetailScreen>(tester, find.text('Start focus mode'), delta: -250);
    expect(find.byType(FocusModeScreen), findsOneWidget);
    expect(focusRepo.sessions.length, 1);

    await tester.tap(find.text('Pause session'));
    await tester.pumpAndSettle();
    expect(focusRepo.sessions.values.single.status, 'paused');

    await tester.tap(find.text('Resume session'));
    await tester.pumpAndSettle();
    expect(focusRepo.sessions.values.single.status, 'active');

    await tester.tap(find.text('Finish session'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Finish'));
    await tester.pumpAndSettle();

    // S19 summary reads finished session and persists edited session note.
    expect(find.byType(SessionSummaryScreen), findsOneWidget);
    expect(focusRepo.sessions.values.single.status, 'finished');
    await tester.scrollUntilVisible(
      find.text('GitHub activity · 2 commits pushed'),
      250,
      scrollable: find.descendant(of: find.byType(SessionSummaryScreen), matching: find.byType(Scrollable)).first,
    );
    expect(find.text('to octo/kairon · just now'), findsOneWidget);
    await scrollAndTap<SessionSummaryScreen>(tester, find.text('Edit'));
    await tester.enterText(find.byType(TextField), 'Pick up with AVL balance factor tomorrow.');
    await tester.tap(find.widgetWithText(FilledButton, 'Save note'));
    await tester.pumpAndSettle();
    expect(find.text('Pick up with AVL balance factor tomorrow.'), findsOneWidget);
    expect(focusRepo.sessions.values.single.note, 'Pick up with AVL balance factor tomorrow.');
  });
}
