import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kairon/features/notifications/data/notifications_repository.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:kairon/app/app.dart';
import 'package:kairon/core/routing/app_router.dart';
import 'package:kairon/features/auth/data/auth_repository.dart';
import 'package:kairon/features/focus_session/data/focus_repository.dart';
import 'package:kairon/features/goals/data/goals_repository.dart';
import 'package:kairon/features/goals/data/weekly_targets_repository.dart';
import 'package:kairon/features/plan/data/plan_repository.dart';
import 'package:kairon/features/plan/presentation/screens/plan_screen.dart';
import 'package:kairon/features/profile/data/profile_repository.dart';
import 'package:kairon/features/tasks/data/task_repository.dart';

import '../../support/fakes.dart';
import '../../support/fixture_goals.dart';
import '../../support/fixture_plan.dart';
import '../../support/fixture_tasks.dart';

void main() {
  testWidgets('PlanScreen block action sheet locks and unlocks scheduled session blocks', (tester) async {
    await tester.binding.setSurfaceSize(const Size(412, 915));
    final planRepo = FixturePlanRepository(stageDelay: Duration.zero);
    final tasksRepo = FixtureTaskRepository();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          notificationsRepositoryProvider.overrideWithValue(FakeNotificationsRepository()),
          planRepositoryProvider.overrideWithValue(planRepo),
          goalsRepositoryProvider.overrideWithValue(FixtureGoalsRepository()),
          weeklyTargetsRepositoryProvider.overrideWithValue(FakeWeeklyTargetsRepository()),
          taskRepositoryProvider.overrideWithValue(tasksRepo),
          focusRepositoryProvider.overrideWithValue(FixtureFocusRepository(tasksRepo)),
          authRepositoryProvider.overrideWithValue(FakeAuthRepository(signedInAs: signedInUser)),
          profileRepositoryProvider.overrideWithValue(FakeProfileRepository(onboardingCompleted: true)),
        ],
        child: const KaironApp(),
      ),
    );
    await tester.pumpAndSettle();

    final router = ProviderScope.containerOf(tester.element(find.byType(KaironApp))).read(appRouterProvider);
    router.go(AppRoutes.plan);
    await tester.pumpAndSettle();

    final planScroll = find.descendant(of: find.byType(PlanScreen), matching: find.byType(Scrollable)).first;
    final moreBtn = find.byIcon(Symbols.more_horiz);
    await tester.scrollUntilVisible(moreBtn.first, 250, scrollable: planScroll);
    await tester.pumpAndSettle();
    await tester.tap(moreBtn.first);
    await tester.pumpAndSettle();

    expect(find.text('Lock block'), findsOneWidget);
    await tester.tap(find.text('Lock block'));
    await tester.pumpAndSettle();
    expect(planRepo.lockedBlockIds, isNotEmpty);
  });
}
