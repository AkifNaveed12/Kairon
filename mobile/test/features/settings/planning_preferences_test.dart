import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kairon/features/notifications/data/notifications_repository.dart';
import 'package:kairon/app/app.dart';
import 'package:kairon/core/routing/app_router.dart';
import 'package:kairon/features/auth/data/auth_repository.dart';
import 'package:kairon/features/goals/data/goals_repository.dart';
import 'package:kairon/features/goals/data/weekly_targets_repository.dart';
import 'package:kairon/features/plan/data/plan_repository.dart';
import 'package:kairon/features/profile/data/profile_repository.dart';
import 'package:kairon/features/settings/data/integrations_repository.dart';
import 'package:kairon/features/tasks/data/task_repository.dart';

import '../../support/fakes.dart';
import '../../support/fixture_goals.dart';
import '../../support/fixture_plan.dart';
import '../../support/fixture_tasks.dart';

void main() {
  testWidgets('Settings planning preferences validates conflicts and saves valid pacing', (tester) async {
    await tester.binding.setSurfaceSize(const Size(412, 915));
    final profileRepo = FakeProfileRepository(onboardingCompleted: true);
    final tasksRepo = FixtureTaskRepository();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          notificationsRepositoryProvider.overrideWithValue(FakeNotificationsRepository()),
          authRepositoryProvider.overrideWithValue(FakeAuthRepository(signedInAs: signedInUser)),
          profileRepositoryProvider.overrideWithValue(profileRepo),
          integrationsRepositoryProvider.overrideWithValue(FakeIntegrationsRepository()),
          planRepositoryProvider.overrideWithValue(FixturePlanRepository(stageDelay: Duration.zero)),
          goalsRepositoryProvider.overrideWithValue(FixtureGoalsRepository()),
          weeklyTargetsRepositoryProvider.overrideWithValue(FakeWeeklyTargetsRepository()),
          taskRepositoryProvider.overrideWithValue(tasksRepo),
        ],
        child: const KaironApp(),
      ),
    );
    await tester.pumpAndSettle();

    final router = ProviderScope.containerOf(tester.element(find.byType(KaironApp))).read(appRouterProvider);
    router.go(AppRoutes.settings);
    await tester.pumpAndSettle();

    expect(find.text('Planning preferences'), findsOneWidget);
    await tester.tap(find.text('Planning preferences'));
    await tester.pumpAndSettle();
    expect(find.text('Daily pacing mode'), findsOneWidget);

    // Inverted day lengths trigger client validation and block save.
    await tester.enterText(find.byKey(const Key('pref-min-day')), '240');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save preferences'));
    await tester.pumpAndSettle();
    expect(find.text('Minimum day length cannot exceed normal day length.'), findsOneWidget);
    expect(profileRepo.preferences.dayMode, DayMode.normal);

    // Valid values + Minimum viable mode + 45m session + 15m break persist cleanly.
    await tester.enterText(find.byKey(const Key('pref-min-day')), '60');
    await tester.tap(find.text('Minimum viable'));
    await tester.tap(find.text('45m'));
    await tester.tap(find.text('15m'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Save preferences'));
    await tester.pumpAndSettle();

    expect(profileRepo.preferences.dayMode, DayMode.minimum);
    expect(profileRepo.preferences.preferredSessionMinutes, 45);
    expect(profileRepo.preferences.breakMinutes, 15);
    expect(find.textContaining('Minimum viable'), findsOneWidget);
  });
}
