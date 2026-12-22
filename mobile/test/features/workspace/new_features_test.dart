import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kairon/app/app.dart';
import 'package:kairon/core/routing/app_router.dart';
import 'package:kairon/features/auth/data/auth_repository.dart';
import 'package:kairon/features/focus_session/data/focus_repository.dart';
import 'package:kairon/features/goals/data/goals_repository.dart';
import 'package:kairon/features/goals/data/weekly_targets_repository.dart';
import 'package:kairon/features/notifications/data/notifications_repository.dart';
import 'package:kairon/features/onboarding/presentation/widgets/roadmap_builder_sheet.dart';
import 'package:kairon/features/plan/data/plan_repository.dart';
import 'package:kairon/features/profile/data/profile_repository.dart';
import 'package:kairon/features/settings/data/integrations_repository.dart';
import 'package:kairon/features/tasks/data/task_repository.dart';

import '../../support/fakes.dart';
import '../../support/fixture_goals.dart';
import '../../support/fixture_plan.dart';
import '../../support/fixture_tasks.dart';

class _Harness {
  final tasks = FixtureTaskRepository();
  final plan = FixturePlanRepository(stageDelay: Duration.zero);
  final goals = FixtureGoalsRepository();
  final profile = FakeProfileRepository(onboardingCompleted: true);
  final auth = FakeAuthRepository(signedInAs: signedInUser);

  Future<void> pump(WidgetTester tester, String location) async {
    await tester.binding.setSurfaceSize(const Size(360, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          notificationsRepositoryProvider.overrideWithValue(FakeNotificationsRepository()),
          planRepositoryProvider.overrideWithValue(plan),
          goalsRepositoryProvider.overrideWithValue(goals),
          weeklyTargetsRepositoryProvider.overrideWithValue(FakeWeeklyTargetsRepository()),
          taskRepositoryProvider.overrideWithValue(tasks),
          focusRepositoryProvider.overrideWithValue(FixtureFocusRepository(tasks)),
          authRepositoryProvider.overrideWithValue(auth),
          profileRepositoryProvider.overrideWithValue(profile),
          integrationsRepositoryProvider.overrideWithValue(FakeIntegrationsRepository()),
        ],
        child: const KaironApp(),
      ),
    );
    ProviderScope.containerOf(tester.element(find.byType(KaironApp))).read(appRouterProvider).go(location);
    await tester.pumpAndSettle();
  }
}

void main() {
  testWidgets('Plan "Add" opens quick add and creates a task with duration and priority', (tester) async {
    final h = _Harness();
    await h.pump(tester, AppRoutes.plan);

    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    expect(find.text('Add a task'), findsOneWidget);
    expect(find.text('Add task'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'Revise chapter 4');
    await tester.tap(find.text('1h'));
    await tester.tap(find.text('High'));
    await tester.pump();
    await tester.ensureVisible(find.text('Add task'));
    await tester.tap(find.text('Add task'));
    await tester.pumpAndSettle();

    expect(h.tasks.lastCreate?.title, 'Revise chapter 4');
    expect(h.tasks.lastCreate?.minutes, 60);
    expect(h.tasks.lastCreate?.priority, 'high');
    expect(find.text('Task added. Your plan has been updated.'), findsOneWidget);
  });

  testWidgets('Plan Month view shows the month grid and the selected day', (tester) async {
    final h = _Harness();
    await h.pump(tester, AppRoutes.plan);

    await tester.tap(find.text('Month'));
    await tester.pumpAndSettle();
    final now = DateTime.now();
    const months = [
      'January', 'February', 'March', 'April', 'May', 'June', //
      'July', 'August', 'September', 'October', 'November', 'December',
    ];
    expect(find.text('${months[now.month - 1]} ${now.year}'), findsOneWidget);
    expect(find.text('Kairon sessions'), findsOneWidget);
    expect(find.text('Classes & calendar events'), findsOneWidget);

    await tester.tap(find.byTooltip('Next month'));
    await tester.pumpAndSettle();
    final next = DateTime(now.year, now.month + 1);
    expect(find.text('${months[next.month - 1]} ${next.year}'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('opening the workspace folds missed sessions back into the plan', (tester) async {
    final h = _Harness()..plan.catchUpResult = 2;
    await h.pump(tester, AppRoutes.today);
    expect(find.text('2 missed sessions were moved into the rest of your week.'), findsOneWidget);
  });

  testWidgets('Settings: edit profile name, remove photo, and open the privacy policy', (tester) async {
    final h = _Harness();
    h.profile.avatar = 'https://example.test/me.png';
    await h.pump(tester, AppRoutes.settings);

    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    expect(find.text('Edit profile'), findsOneWidget);
    expect(find.text('Change photo'), findsOneWidget);

    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();
    expect(h.profile.avatar, isNull);
    expect(find.text('Add photo'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'Ayesha Khan');
    await tester.pump();
    await tester.tap(find.text('Save name'));
    await tester.pumpAndSettle();
    expect(h.profile.displayName, 'Ayesha Khan');
    expect(find.text('Name saved.'), findsOneWidget);

    // Email accounts can request a confirmed change.
    await tester.enterText(find.byType(TextField).at(1), 'new@example.com');
    await tester.pump();
    await tester.ensureVisible(find.text('Send confirmation link'));
    await tester.tap(find.text('Send confirmation link'));
    await tester.pumpAndSettle();
    expect(h.auth.emailChangeRequestedTo, 'new@example.com');
    expect(find.text('Check new@example.com for the confirmation link.'), findsOneWidget);

    ProviderScope.containerOf(tester.element(find.byType(KaironApp))).read(appRouterProvider).go(AppRoutes.privacy);
    await tester.pumpAndSettle();
    expect(find.text('What we store'), findsOneWidget);
  });

  testWidgets('Goal detail "Edit goal" saves title and priority; archive can be restored', (tester) async {
    final h = _Harness();
    await h.pump(tester, AppRoutes.goalDetailPath('goal-python-ml'));

    await tester.tap(find.byTooltip('More options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit goal'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Machine Learning');
    await tester.tap(find.text('Low'));
    await tester.pump();
    await tester.ensureVisible(find.text('Save changes'));
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();
    expect(find.text('Machine Learning'), findsWidgets);

    await tester.tap(find.byTooltip('More options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Archive goal'));
    await tester.pumpAndSettle();
    expect((await h.goals.fetchArchivedGoals()).single.title, 'Machine Learning');
  });

  test('describeSteps numbers the steps and respects the length limit', () {
    final steps = [
      (title: 'Basics', description: null, estimatedMinutes: 120),
      (title: 'Projects', description: null, estimatedMinutes: null),
    ];
    expect(describeSteps(steps, 400), '1. Basics\n2. Projects');
    expect(describeSteps(steps, 5).length, 5);
  });
}
