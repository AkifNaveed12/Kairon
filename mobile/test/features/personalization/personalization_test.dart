import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kairon/core/theme/app_theme.dart';
import 'package:kairon/features/auth/data/auth_repository.dart';
import 'package:kairon/features/goals/data/goals_repository.dart';
import 'package:kairon/features/personalization/data/personalization_repository.dart';
import 'package:kairon/features/plan/data/plan_repository.dart';
import 'package:kairon/features/profile/data/profile_repository.dart';
import 'package:kairon/features/settings/data/integrations_repository.dart';
import 'package:kairon/features/settings/presentation/screens/settings_screen.dart';

import '../../support/fakes.dart';
import '../../support/fixture_goals.dart';
import '../../support/fixture_plan.dart';

void main() {
  testWidgets('Settings -> Adaptive personalization displays signals, toggles enabled, and applies proposals', (
    tester,
  ) async {
    final repo = FakePersonalizationRepository();
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(FakeAuthRepository(signedInAs: signedInUser)),
          profileRepositoryProvider.overrideWithValue(FakeProfileRepository(onboardingCompleted: true)),
          goalsRepositoryProvider.overrideWithValue(FixtureGoalsRepository()),
          planRepositoryProvider.overrideWithValue(FixturePlanRepository(stageDelay: Duration.zero)),
          integrationsRepositoryProvider.overrideWithValue(FakeIntegrationsRepository()),
          personalizationRepositoryProvider.overrideWithValue(repo),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const SettingsScreen(),
          builder: (context, child) =>
              MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.3)), child: child!),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Adaptive personalization'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('Adaptive personalization'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Adaptive personalization'));
    await tester.pumpAndSettle();

    expect(find.text('Preferred focus window'), findsOneWidget);
    expect(find.text('Adjust preferred block to 45m'), findsOneWidget);

    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();
    expect(repo.accepted, 1);
    expect(find.text('Adjust preferred block to 45m'), findsNothing);

    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(repo.state.enabled, isFalse);
  });
}
