import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kairon/features/notifications/data/notifications_repository.dart';
import 'package:kairon/app/app.dart';
import 'package:kairon/core/routing/app_router.dart';
import 'package:kairon/features/auth/data/auth_repository.dart';
import 'package:kairon/features/focus_session/data/focus_repository.dart';
import 'package:kairon/features/focus_session/presentation/screens/session_summary_screen.dart';
import 'package:kairon/features/goals/presentation/screens/goal_detail_screen.dart';
import 'package:kairon/features/goals/presentation/screens/step_detail_screen.dart';
import 'package:kairon/features/goals/data/weekly_targets_repository.dart';
import 'package:kairon/features/goals/data/goals_repository.dart';
import 'package:kairon/features/plan/data/plan_repository.dart';
import 'package:kairon/features/profile/data/profile_repository.dart';
import 'package:kairon/features/tasks/data/task_repository.dart';
import 'package:kairon/features/tasks/presentation/screens/task_detail_screen.dart';
import 'package:kairon/features/today/presentation/screens/today_screen.dart';
import 'package:kairon/shared/widgets/checklist_item_card.dart';

import '../../support/fixture_goals.dart';
import '../../support/fixture_plan.dart';
import '../../support/fixture_tasks.dart';
import '../../support/fakes.dart';

Future<void> scrollAndTap<T extends Widget>(WidgetTester tester, Finder finder, {double delta = 300}) async {
  final scrollable = find.descendant(of: find.byType(T), matching: find.byType(Scrollable)).first;
  await tester.scrollUntilVisible(finder, delta, scrollable: scrollable);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('workspace navigation and S13–S21 flow at 360dp with 1.3x text scale', (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 800));
    final tasksRepo = FixtureTaskRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          notificationsRepositoryProvider.overrideWithValue(FakeNotificationsRepository()),
          planRepositoryProvider.overrideWithValue(FixturePlanRepository(stageDelay: Duration.zero)),
          goalsRepositoryProvider.overrideWithValue(FixtureGoalsRepository()),
          weeklyTargetsRepositoryProvider.overrideWithValue(FakeWeeklyTargetsRepository()),
          taskRepositoryProvider.overrideWithValue(tasksRepo),
          focusRepositoryProvider.overrideWithValue(FixtureFocusRepository(tasksRepo)),
          authRepositoryProvider.overrideWithValue(FakeAuthRepository(signedInAs: signedInUser)),
          profileRepositoryProvider.overrideWithValue(FakeProfileRepository(onboardingCompleted: true)),
        ],
        child: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.3)),
          child: const KaironApp(),
        ),
      ),
    );

    // Jump straight into Today workspace (simulating post-onboarding entry).
    ProviderScope.containerOf(tester.element(find.byType(KaironApp))).read(appRouterProvider).go(AppRoutes.today);
    await tester.pumpAndSettle();
    final todayScroll = find.descendant(of: find.byType(TodayScreen), matching: find.byType(Scrollable)).first;
    await tester.scrollUntilVisible(find.text('Today’s Schedule'), 200, scrollable: todayScroll);
    expect(find.text('Today’s Schedule'), findsOneWidget);

    // Switch to Plan tab (S13) and toggle Today | Week | Upcoming.
    await tester.tap(find.text('Plan'));
    await tester.pumpAndSettle();
    expect(find.text('SCHEDULE & HORIZON'), findsOneWidget);
    await tester.tap(find.text('Upcoming'));
    await tester.pumpAndSettle();
    expect(find.text('This week summary'), findsOneWidget);
    await tester.tap(find.text('Week'));
    await tester.pumpAndSettle();

    // Switch to Goals tab (S14).
    await tester.tap(find.text('Goals'));
    await tester.pumpAndSettle();
    expect(find.text('Python & Machine Learning'), findsOneWidget);

    // Open Goal Detail (S15).
    await tester.tap(find.text('Python & Machine Learning'));
    await tester.pumpAndSettle();
    final goalScroll = find.descendant(of: find.byType(GoalDetailScreen), matching: find.byType(Scrollable)).first;
    await tester.scrollUntilVisible(find.text('Roadmap Steps'), 300, scrollable: goalScroll);
    expect(find.text('Roadmap Steps'), findsOneWidget);

    // Open Step Detail (S16) and toggle a task.
    await scrollAndTap<GoalDetailScreen>(tester, find.text('Details →'));
    expect(find.text('3 of 6 tasks (50%)'), findsOneWidget);
    final stepScroll = find.descendant(of: find.byType(StepDetailScreen), matching: find.byType(Scrollable)).first;
    await tester.scrollUntilVisible(find.text('Work Breakdown'), 300, scrollable: stepScroll);
    expect(find.text('Work Breakdown'), findsOneWidget);

    // Open Task Detail (S17) from scheduled work item.
    await scrollAndTap<StepDetailScreen>(
      tester,
      find.descendant(of: find.byType(ChecklistItemCard), matching: find.text('Delete node operation & edge cases')),
    );
    expect(find.text('Start focus mode'), findsOneWidget);
    final taskScroll = find.descendant(of: find.byType(TaskDetailScreen), matching: find.byType(Scrollable)).first;
    await tester.scrollUntilVisible(find.text('SCOPE & ACCEPTANCE'), 300, scrollable: taskScroll);
    expect(find.text('SCOPE & ACCEPTANCE'), findsOneWidget);

    // Enter Focus Mode (S18) — dark full screen without bottom nav.
    await scrollAndTap<TaskDetailScreen>(tester, find.text('Start focus mode'), delta: -300);
    expect(find.text('FOCUS MODE'), findsOneWidget);
    expect(find.text('Pause session'), findsOneWidget);
    expect(find.text('Settings'), findsNothing);

    // Pause and resume inside Focus Mode.
    await tester.tap(find.text('Pause session'));
    await tester.pumpAndSettle();
    expect(find.text('Resume session'), findsOneWidget);

    // Finish session -> S19 Session Summary -> S20 Today (What changed?) -> S21 Plan (Upcoming).
    await tester.tap(find.text('Finish session'));
    await tester.pumpAndSettle();
    expect(find.text('Finish session?'), findsOneWidget);
    await tester.tap(find.text('Finish'));
    await tester.pumpAndSettle();
    expect(find.text('Session complete'), findsOneWidget);

    final summaryScroll = find
        .descendant(of: find.byType(SessionSummaryScreen), matching: find.byType(Scrollable))
        .first;
    await tester.scrollUntilVisible(find.text('Plan updated'), 300, scrollable: summaryScroll);
    expect(find.text('Plan updated'), findsOneWidget);

    await scrollAndTap<SessionSummaryScreen>(tester, find.text('Back to Today'));
    expect(find.text('Plan updated after your last session'), findsOneWidget);
    await tester.tap(find.text('What changed? (3 adjustments)'));
    await tester.pumpAndSettle();
    expect(find.text('Moved from 16:00 → 20:45'), findsOneWidget);

    await scrollAndTap<TodayScreen>(tester, find.text('View full schedule in Plan'));
    expect(find.text('This week summary'), findsOneWidget);
  });
}
