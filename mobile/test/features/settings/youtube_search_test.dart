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
  testWidgets('Settings YouTube searches and saves a video; already-saved results show Saved', (tester) async {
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

    await tester.scrollUntilVisible(find.text('YouTube'), 250, scrollable: find.byType(Scrollable).first);
    await tester.ensureVisible(find.text('YouTube'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('YouTube'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'dijkstra');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.text('CS Basics · 11 min'), findsOneWidget);
    expect(find.text('Uni · 24 videos'), findsOneWidget);
    expect(find.text('Saved'), findsOneWidget); // the playlist was saved before

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(repo.youtubeSaves.single.$1, 'https://www.youtube.com/watch?v=abcdefghijk');
    expect(find.text('Saved'), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });
}
