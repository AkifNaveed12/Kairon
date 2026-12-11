import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kairon/app/app.dart';
import 'package:kairon/core/routing/app_router.dart';
import 'package:kairon/features/auth/data/auth_repository.dart';
import 'package:kairon/features/goals/data/goals_repository.dart';
import 'package:kairon/features/goals/data/weekly_targets_repository.dart';
import 'package:kairon/features/notifications/data/notifications_repository.dart';
import 'package:kairon/features/notifications/data/session_reminders.dart';
import 'package:kairon/features/plan/data/plan_repository.dart';
import 'package:kairon/features/plan/domain/plan_models.dart';
import 'package:kairon/features/profile/data/profile_repository.dart';
import 'package:kairon/features/settings/data/integrations_repository.dart';
import 'package:kairon/features/tasks/data/task_repository.dart';

import '../../support/fakes.dart';
import '../../support/fixture_goals.dart';
import '../../support/fixture_plan.dart';
import '../../support/fixture_tasks.dart';

ScheduleBlock _session(DateTime start, {BlockStatus status = BlockStatus.upcoming}) => ScheduleBlock(
  title: 'Study',
  kind: BlockKind.session,
  start: start,
  end: start.add(const Duration(hours: 1)),
  status: status,
);

void main() {
  test('reminderTargets skips past, started, quiet-hour and disabled sessions', () {
    final now = DateTime(2026, 12, 5, 12);
    final day = DateTime(2026, 12, 5);
    final plan = TodayPlan(
      today: DayPlan(
        date: day,
        blocks: [
          _session(DateTime(2026, 12, 5, 12, 5)), // reminder time already passed
          _session(DateTime(2026, 12, 5, 15)), // ok
          _session(DateTime(2026, 12, 5, 16), status: BlockStatus.completed),
          _session(DateTime(2026, 12, 5, 23)), // reminder at 22:50 → quiet
        ],
      ),
      tomorrow: DayPlan(date: day.add(const Duration(days: 1)), blocks: [_session(DateTime(2026, 12, 6, 6))]),
    );
    const quiet = NotificationPrefs(
      quietStart: TimeOfDay(hour: 22, minute: 0),
      quietEnd: TimeOfDay(hour: 7, minute: 0),
    );
    expect(reminderTargets(plan, quiet, now).map((b) => b.start), [DateTime(2026, 12, 5, 15)]);
    expect(reminderTargets(plan, const NotificationPrefs(), now).length, 3);
    expect(reminderTargets(plan, const NotificationPrefs(disabled: {'session_reminder'}), now), isEmpty);
  });

  testWidgets('Bell shows unread count; feed marks read and deep-links; preferences save', (tester) async {
    await tester.binding.setSurfaceSize(const Size(412, 915));
    final repo = FakeNotificationsRepository(
      items: [
        AppNotification(
          id: 'n1',
          category: 'integration',
          title: 'Reconnect GitHub',
          body: 'Reconnect in Settings.',
          deepLink: AppRoutes.settings,
          at: DateTime.now(),
        ),
        AppNotification(
          id: 'n2',
          category: 'weekly_review',
          title: 'Your week has been rebalanced',
          at: DateTime.now(),
        ),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          notificationsRepositoryProvider.overrideWithValue(repo),
          authRepositoryProvider.overrideWithValue(FakeAuthRepository(signedInAs: signedInUser)),
          profileRepositoryProvider.overrideWithValue(FakeProfileRepository(onboardingCompleted: true)),
          integrationsRepositoryProvider.overrideWithValue(FakeIntegrationsRepository()),
          planRepositoryProvider.overrideWithValue(FixturePlanRepository(stageDelay: Duration.zero)),
          goalsRepositoryProvider.overrideWithValue(FixtureGoalsRepository()),
          weeklyTargetsRepositoryProvider.overrideWithValue(FakeWeeklyTargetsRepository()),
          taskRepositoryProvider.overrideWithValue(FixtureTaskRepository()),
        ],
        child: const KaironApp(),
      ),
    );
    await tester.pumpAndSettle();
    final router = ProviderScope.containerOf(tester.element(find.byType(KaironApp))).read(appRouterProvider);
    router.go(AppRoutes.today);
    await tester.pumpAndSettle();

    expect(find.byTooltip('Notifications, 2 unread'), findsOneWidget);
    await tester.tap(find.byTooltip('Notifications, 2 unread'));
    await tester.pumpAndSettle();
    expect(find.text('Your week has been rebalanced'), findsOneWidget);

    await tester.tap(find.text('Reconnect GitHub'));
    await tester.pumpAndSettle();
    expect(repo.readIds, {'n1'});
    expect(router.routeInformationProvider.value.uri.path, AppRoutes.settings);
    expect(find.byTooltip('Notifications, 1 unread'), findsOneWidget);

    // Settings → Reminders & updates: turn off missed sessions and enable quiet hours.
    await tester.scrollUntilVisible(find.text('Reminders & updates'), 200, scrollable: find.byType(Scrollable).first);
    await tester.ensureVisible(find.text('Reminders & updates'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reminders & updates'));
    await tester.pumpAndSettle();
    expect(find.text('Missed sessions'), findsOneWidget);
    await tester.tap(find.text('Missed sessions'));
    await tester.pumpAndSettle();
    expect(tester.widget<SwitchListTile>(find.widgetWithText(SwitchListTile, 'Missed sessions')).value, isFalse);
    await tester.tap(find.text('Quiet hours'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Save'));
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(repo.prefs.disabled, {'missed_session'});
    expect(repo.prefs.quietStart, const TimeOfDay(hour: 22, minute: 0));
    expect(repo.prefs.quietEnd, const TimeOfDay(hour: 7, minute: 0));
  });
}
