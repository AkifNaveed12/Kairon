import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kairon/core/theme/app_theme.dart';
import 'package:kairon/features/auth/data/auth_repository.dart';
import 'package:kairon/features/goals/data/goals_repository.dart';
import 'package:kairon/features/plan/data/plan_repository.dart';
import 'package:kairon/features/profile/data/profile_repository.dart';
import 'package:kairon/features/settings/data/integrations_repository.dart';
import 'package:kairon/features/settings/presentation/screens/settings_screen.dart';

import '../../support/fakes.dart';
import '../../support/fixture_goals.dart';
import '../../support/fixture_plan.dart';

void main() {
  testWidgets('Settings Notion connects, imports a page and a database into a goal, and disconnects', (tester) async {
    final repo = FakeIntegrationsRepository();
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(FakeAuthRepository(signedInAs: signedInUser)),
          profileRepositoryProvider.overrideWithValue(FakeProfileRepository(onboardingCompleted: true)),
          goalsRepositoryProvider.overrideWithValue(FixtureGoalsRepository()),
          planRepositoryProvider.overrideWithValue(FixturePlanRepository(stageDelay: Duration.zero)),
          integrationsRepositoryProvider.overrideWithValue(repo),
          externalUrlLauncherProvider.overrideWithValue((uri) async => true),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const SettingsScreen(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.3)),
            child: child!,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(find.text('Notion'), 250, scrollable: find.byType(Scrollable).first);
    await tester.ensureVisible(find.text('Notion'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Notion'));
    await tester.pumpAndSettle();
    // A bad pasted token can't be submitted until it looks like one.
    expect(tester.widget<OutlinedButton>(find.widgetWithText(OutlinedButton, 'Connect with token')).onPressed, isNull);
    await tester.tap(find.text('Use the Kairon demo workspace'));
    await tester.pumpAndSettle();
    expect(repo.tokenConnects.single, ('notion', null));
    expect(find.text('Connected to the Kairon demo workspace.'), findsOneWidget);

    expect(find.text('Import selected'), findsOneWidget);
    await tester.tap(find.text('Graph notes'));
    await tester.tap(find.text('Assignments · tasks'));
    await tester.pumpAndSettle();
    // A database was picked, so a goal can receive its rows.
    await tester.ensureVisible(find.text('Python & ML'));
    await tester.tap(find.text('Python & ML'));
    await tester.pump();
    await tester.ensureVisible(find.text('Import selected'));
    await tester.tap(find.text('Import selected'));
    await tester.pumpAndSettle();
    final (ids, goalId) = repo.notionImports.single;
    expect(ids, ['page-1', 'db-1']);
    expect(goalId, 'goal-python-ml');
    expect(find.text('3 new · 0 updated · 0 unchanged. 1 no longer shared.'), findsOneWidget);
    expect(find.text('Graph notes · imported'), findsOneWidget);

    await tester.ensureVisible(find.text('Disconnect'));
    await tester.tap(find.text('Disconnect'));
    await tester.pumpAndSettle();
    expect(repo.notion.status, 'disconnected');
    expect(tester.takeException(), isNull);
  });
}
