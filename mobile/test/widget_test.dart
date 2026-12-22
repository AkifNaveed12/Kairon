import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kairon/features/notifications/data/notifications_repository.dart';
import 'package:go_router/go_router.dart';
import 'package:kairon/app/app.dart';
import 'package:kairon/features/auth/data/auth_repository.dart';
import 'package:kairon/features/focus_session/data/focus_repository.dart';
import 'package:kairon/features/goals/data/weekly_targets_repository.dart';
import 'package:kairon/features/goals/data/goals_repository.dart';
import 'package:kairon/features/plan/data/plan_repository.dart';
import 'package:kairon/features/profile/data/profile_repository.dart';
import 'package:kairon/features/schedule/data/calendar_repository.dart';
import 'package:kairon/features/tasks/data/task_repository.dart';

import 'support/fixture_goals.dart';
import 'support/fixture_plan.dart';
import 'support/fixture_tasks.dart';
import 'support/fakes.dart';

Future<void> tapText(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text).last);
  await tester.tap(find.text(text).last);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('full first-run flow: splash → onboarding → plan → today', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 884));
    final profile = FakeProfileRepository();
    final calendar = FakeCalendarRepository();
    final goalsRepo = FixtureGoalsRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          notificationsRepositoryProvider.overrideWithValue(FakeNotificationsRepository()),
          calendarRepositoryProvider.overrideWithValue(calendar),
          planRepositoryProvider.overrideWithValue(
            FixturePlanRepository(stageDelay: Duration.zero, onGenerateComplete: () => profile.onboardingCompleted = true),
          ),
          goalsRepositoryProvider.overrideWithValue(goalsRepo),
          weeklyTargetsRepositoryProvider.overrideWithValue(FakeWeeklyTargetsRepository()),
          taskRepositoryProvider.overrideWithValue(FixtureTaskRepository()),
          focusRepositoryProvider.overrideWithValue(FixtureFocusRepository()),
          authRepositoryProvider.overrideWithValue(FakeAuthRepository()),
          profileRepositoryProvider.overrideWithValue(profile),
        ],
        child: const KaironApp(),
      ),
    );

    expect(find.text('Preparing your workspace'), findsOneWidget);
    await tester.pumpAndSettle();

    await tapText(tester, 'Get started');
    await tapText(tester, 'Continue with email');

    // Email form: switch to sign-up, empty submit shows validation, valid input continues.
    await tapText(tester, 'Create an account');
    await tapText(tester, 'Create account');
    expect(find.text('Enter your name.'), findsOneWidget);
    expect(find.text('Enter your email address.'), findsOneWidget);
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Ayesha Khan');
    await tester.enterText(fields.at(1), 'ayesha@example.com');
    await tester.enterText(fields.at(2), 'short');
    await tapText(tester, 'Create account');
    expect(find.text('Use at least 8 characters.'), findsOneWidget);
    await tester.enterText(fields.at(2), 'a-long-password');
    await tapText(tester, 'Create account');

    // S04: Continue is disabled until a domain is chosen.
    final continueButton = find.widgetWithText(FilledButton, 'Continue');
    expect(tester.widget<FilledButton>(continueButton).onPressed, isNull);
    await tester.tap(find.bySemanticsLabel('Learning'));
    await tester.pumpAndSettle();
    expect(find.text('Active focus'), findsOneWidget);
    await tester.tap(continueButton);
    await tester.pumpAndSettle();

    // S05: the manual entry sheet needs a name and at least one day; saved commitments are listed.
    expect(find.text('Let’s start with your schedule.'), findsOneWidget);
    await tapText(tester, 'Add manually');
    final add = find.widgetWithText(FilledButton, 'Add commitment');
    await tester.enterText(find.byType(TextField), 'Data Structures');
    await tester.pump();
    expect(tester.widget<FilledButton>(add).onPressed, isNull);
    await tester.tap(find.bySemanticsLabel('Monday'));
    await tester.tap(find.bySemanticsLabel('Wednesday'));
    await tester.pump();
    expect(find.text('1h'), findsOneWidget);
    await tapText(tester, 'Add commitment');
    expect(calendar.items.single.weekdays, [1, 3]);
    expect(find.text('Data Structures'), findsOneWidget);
    expect(find.textContaining('Mon, Wed · 09:00 – 10:00'), findsOneWidget);
    await tapText(tester, 'Continue');

    // Routine & sleep: a suggested routine opens pre-filled for every day; bedtime extension is saved.
    expect(find.text('Your daily rhythm.'), findsOneWidget);
    await tapText(tester, 'Dinner');
    await tapText(tester, 'Add routine');
    expect(calendar.items.last.weekdays, [1, 2, 3, 4, 5, 6, 7]);
    expect(find.textContaining('20:00 – 20:30'), findsOneWidget);
    await tapText(tester, 'Up to 1 h');
    await tapText(tester, 'Continue');
    expect(profile.preferences.maxSleepDelayMinutes, 60);

    // S06: blank titles are rejected; real ones are trimmed and listed.
    await tapText(tester, 'Add goal');
    expect(find.byTooltip('Remove goal'), findsNothing);
    await tester.enterText(find.byType(TextField), '  Finish backend course  ');
    await tapText(tester, 'Add goal');
    expect(find.text('Finish backend course'), findsOneWidget);
    expect((await goalsRepo.fetchGoals()).first.title, 'Finish backend course'); // saved server-side
    await tapText(tester, 'Continue');

    // S07: Add roadmap needs a description; the goal selector defaults to the goal just added. Without one the
    // button explains what is missing instead of sitting greyed out (user feedback, 2026-12-11).
    expect(find.text('Finish backend course'), findsOneWidget);
    await tapText(tester, 'Add roadmap');
    expect(find.textContaining('Describe your roadmap first'), findsOneWidget);
    expect(find.text('How do you want to get there?'), findsOneWidget); // still on S07
    await tester.enterText(find.byType(TextField), 'Node basics, then REST APIs, then a capstone.');
    await tester.pump();
    await tapText(tester, 'Add roadmap');

    // S08
    expect(find.text('For roadmap: Finish backend course'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'https://nodejs.org/docs');
    await tapText(tester, 'Add resource');
    expect(find.text('nodejs.org'), findsOneWidget);
    final saved = goalsRepo.resources.values.single; // saved server-side, linked to the roadmap's goal
    expect(saved.url, 'https://nodejs.org/docs');
    expect(saved.goalId, isNotNull);
    await tapText(tester, 'Continue to my plan');

    // S09 reflects the draft, and Edit returns here instead of moving on.
    expect(find.text('Ready to build your plan?'), findsOneWidget);
    expect(find.text('1 Active'), findsOneWidget);
    expect(find.text('2 Fixed'), findsOneWidget); // the class + the dinner routine
    await tester.tap(find.bySemanticsLabel('Edit goals'));
    await tester.pumpAndSettle();
    await tapText(tester, 'Continue');
    expect(find.text('Ready to build your plan?'), findsOneWidget);

    // S10 → S11
    await tapText(tester, 'Create my plan');
    expect(find.text('Your plan is ready'), findsOneWidget);

    // S11 → S12, with no way back into setup.
    await tester.scrollUntilVisible(find.text('Use this plan'), 300);
    await tapText(tester, 'Use this plan');
    expect(profile.domains, ['learning']);
    expect(profile.onboardingCompleted, isTrue);
    expect(find.text('Today’s Schedule'), findsOneWidget);
    expect(find.text('Start session'), findsOneWidget);
    expect(find.byTooltip('Back'), findsNothing);

    // Resources tab lists resources grouped by goal.
    await tapText(tester, 'Resources');
    expect(find.textContaining('across your goals'), findsOneWidget);

    // Settings shows the signed-in account; delete asks first; sign out returns to Welcome.
    await tester.tap(find.bySemanticsLabel('Settings').last);
    await tester.pumpAndSettle();
    expect(find.text('ayesha@example.com'), findsWidgets);
    final settingsList = find.byType(Scrollable).last;
    await tester.scrollUntilVisible(find.text('Delete account'), 300, scrollable: settingsList);
    await tapText(tester, 'Delete account');
    expect(find.text('Delete your account?'), findsOneWidget);
    await tapText(tester, 'Cancel');
    await tapText(tester, 'Sign out');
    expect(find.text('Get started'), findsOneWidget);
  });

  testWidgets('restored session skips sign-in; signed-out deep links land on Welcome', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 884));
    Widget app(FakeAuthRepository auth) => ProviderScope(
      overrides: [
          notificationsRepositoryProvider.overrideWithValue(FakeNotificationsRepository()),
        authRepositoryProvider.overrideWithValue(auth),
        profileRepositoryProvider.overrideWithValue(FakeProfileRepository(onboardingCompleted: true)),
        planRepositoryProvider.overrideWithValue(FixturePlanRepository(stageDelay: Duration.zero)),
        goalsRepositoryProvider.overrideWithValue(FixtureGoalsRepository()),
        weeklyTargetsRepositoryProvider.overrideWithValue(FakeWeeklyTargetsRepository()),
        taskRepositoryProvider.overrideWithValue(FixtureTaskRepository()),
        focusRepositoryProvider.overrideWithValue(FixtureFocusRepository()),
      ],
      child: const KaironApp(),
    );

    await tester.pumpWidget(app(FakeAuthRepository(signedInAs: signedInUser)));
    await tester.pumpAndSettle();
    expect(find.text('Today’s Schedule'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(app(FakeAuthRepository()));
    final router = GoRouter.of(tester.element(find.byType(Scaffold).first));
    router.go('/settings');
    await tester.pumpAndSettle();
    expect(find.text('Get started'), findsOneWidget);
  });
}
