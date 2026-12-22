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
  testWidgets('Settings GitHub connects, links repos to a goal, syncs and disconnects at 360dp @ 1.3x', (tester) async {
    final repo = FakeIntegrationsRepository();
    Uri? launched;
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
          externalUrlLauncherProvider.overrideWithValue((uri) async {
            launched = uri;
            return true;
          }),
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

    await tester.scrollUntilVisible(find.text('GitHub'), 250, scrollable: find.byType(Scrollable).first);
    await tester.ensureVisible(find.text('GitHub'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('GitHub'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'github_pat_example123');
    await tester.pump();
    await tester.tap(find.text('Connect GitHub'));
    await tester.pumpAndSettle();
    expect(repo.tokenConnects.single, ('github', 'github_pat_example123'));
    expect(launched, isNull); // no browser round trip

    repo.github = const IntegrationStatusItem(provider: 'github', status: 'connected', externalAccountId: 'octo');
    await tester.runAsync(
      () => ProviderScope.containerOf(
        tester.element(find.byType(SettingsScreen)),
      ).read(integrationsProvider.notifier).refresh(),
    );
    await tester.pumpAndSettle();
    expect(find.text('octo'), findsOneWidget);

    // Link a repo to the first active goal.
    await tester.tap(find.text('Python & Machine Learning'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('octo/kairon'));
    await tester.pump();
    await tester.tap(find.text('Save repos'));
    await tester.pumpAndSettle();
    expect(repo.githubLinks, [(goalId: 'goal-python-ml', repo: 'octo/kairon')]);
    expect(find.text('octo/kairon'), findsOneWidget);

    await tester.ensureVisible(find.text('Sync now'));
    await tester.tap(find.text('Sync now'));
    await tester.pumpAndSettle();
    expect(find.text('3 new commits. Not found: octo/old.'), findsOneWidget);

    await tester.ensureVisible(find.text('Disconnect'));
    await tester.tap(find.text('Disconnect'));
    await tester.pumpAndSettle();
    expect(repo.github.status, 'disconnected');
    expect(tester.takeException(), isNull);
  });
}
