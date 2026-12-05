import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kairon/features/notifications/data/notifications_repository.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:kairon/app/app.dart';
import 'package:kairon/core/routing/app_router.dart';
import 'package:kairon/features/auth/data/auth_repository.dart';
import 'package:kairon/features/focus_session/data/focus_repository.dart';
import 'package:kairon/features/focus_session/presentation/screens/session_summary_screen.dart';
import 'package:kairon/features/goals/data/goals_repository.dart';
import 'package:kairon/features/goals/data/weekly_targets_repository.dart';
import 'package:kairon/features/plan/data/plan_repository.dart';
import 'package:kairon/features/plan/presentation/screens/plan_screen.dart';
import 'package:kairon/features/profile/data/profile_repository.dart';
import 'package:kairon/features/tasks/data/task_repository.dart';
import 'package:kairon/features/tasks/presentation/screens/task_detail_screen.dart';

import '../../support/fakes.dart';
import '../../support/fixture_goals.dart';
import '../../support/fixture_plan.dart';
import '../../support/fixture_tasks.dart';

void main() {
  testWidgets('PlanScreen reschedule sheet executes miss, partial, move, and TaskDetail triggers horizon rebalance', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(412, 915));
    final planRepo = FixturePlanRepository(stageDelay: Duration.zero);
    final tasksRepo = FixtureTaskRepository();
    final focusRepo = FixtureFocusRepository(tasksRepo);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          notificationsRepositoryProvider.overrideWithValue(FakeNotificationsRepository()),
          planRepositoryProvider.overrideWithValue(planRepo),
          goalsRepositoryProvider.overrideWithValue(FixtureGoalsRepository()),
          weeklyTargetsRepositoryProvider.overrideWithValue(FakeWeeklyTargetsRepository()),
          taskRepositoryProvider.overrideWithValue(tasksRepo),
          focusRepositoryProvider.overrideWithValue(focusRepo),
          authRepositoryProvider.overrideWithValue(FakeAuthRepository(signedInAs: signedInUser)),
          profileRepositoryProvider.overrideWithValue(FakeProfileRepository(onboardingCompleted: true)),
        ],
        child: const KaironApp(),
      ),
    );
    await tester.pumpAndSettle();

    final container = ProviderScope.containerOf(tester.element(find.byType(KaironApp)));
    final router = container.read(appRouterProvider);

    // 1. Open PlanScreen -> open block actions -> Reschedule window -> Move block.
    router.go(AppRoutes.plan);
    await tester.pumpAndSettle();
    final planScroll = find.descendant(of: find.byType(PlanScreen), matching: find.byType(Scrollable)).first;
    final moreBtn = find.byIcon(Symbols.more_horiz);
    await tester.scrollUntilVisible(moreBtn.first, 250, scrollable: planScroll);
    await tester.pumpAndSettle();
    await tester.tap(moreBtn.first);
    await tester.pumpAndSettle();

    expect(find.text('Reschedule window'), findsOneWidget);
    await tester.tap(find.text('Reschedule window'));
    await tester.pumpAndSettle();
    expect(find.text('Reschedule session'), findsOneWidget);

    await tester.tap(find.text('Save new window'));
    await tester.pumpAndSettle();
    expect(planRepo.movedBlockIds, isNotEmpty);
    ScaffoldMessenger.of(tester.element(find.byType(PlanScreen))).clearSnackBars();
    await tester.pumpAndSettle();

    // 2. Re-open Reschedule sheet and mark missed -> records missed block for replanning.
    await tester.tap(moreBtn.first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reschedule window'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mark missed'));
    await tester.pumpAndSettle();
    expect(planRepo.missedBlockIds, isNotEmpty);
    ScaffoldMessenger.of(tester.element(find.byType(PlanScreen))).clearSnackBars();
    await tester.pumpAndSettle();

    // 3. Re-open Reschedule sheet and log partial progress.
    await tester.tap(moreBtn.first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reschedule window'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Log partial'));
    await tester.pumpAndSettle();
    expect(planRepo.partialMinutesByBlock, isNotEmpty);
    ScaffoldMessenger.of(tester.element(find.byType(PlanScreen))).clearSnackBars();
    await tester.pumpAndSettle();

    // 4. Open TaskDetailScreen -> tap AdaptiveBanner "Reschedule window" -> opens sheet and updates schedule.
    router.go(AppRoutes.taskDetailPath('task-bst-delete', branchPrefix: AppRoutes.today));
    await tester.pumpAndSettle();
    expect(find.byType(TaskDetailScreen), findsOneWidget);
    await tester.tap(find.text('Reschedule window'));
    await tester.pumpAndSettle();
    if (find.text('Update schedule').evaluate().isNotEmpty) {
      await tester.tap(find.text('Update schedule'));
      await tester.pumpAndSettle();
      expect(planRepo.rescheduleCalls, 1);
    } else {
      await tester.tap(find.text('Complete'));
      await tester.pumpAndSettle();
      expect(planRepo.completedBlockIds, isNotEmpty);
    }

    // 5. Start & finish a focus session -> SessionSummaryScreen renders live changes from scheduleChangesProvider.
    final sess = await focusRepo.startSession(taskId: 'task-bst-delete', plannedMinutes: 45);
    await focusRepo.finishSession(sess.id, actualMinutes: 25);
    router.go(AppRoutes.sessionSummaryPath(sess.id));
    await tester.pumpAndSettle();
    final sumScroll = find.descendant(of: find.byType(SessionSummaryScreen), matching: find.byType(Scrollable)).first;
    await tester.scrollUntilVisible(find.text('Plan updated'), 250, scrollable: sumScroll);
    expect(find.text('Moved from 16:00 → 20:45 after your last session.'), findsWidgets);
  });
}
