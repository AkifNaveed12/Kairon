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
  testWidgets('Settings Google Calendar connects via external URL, syncs, and disconnects cleanly at 360dp @ 1.3x', (
    tester,
  ) async {
    final repo = FakeIntegrationsRepository();
    Uri? launchedUri;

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
            launchedUri = uri;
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

    await tester.scrollUntilVisible(find.text('Google Calendar'), 250, scrollable: find.byType(Scrollable).first);
    await tester.ensureVisible(find.text('Google Calendar'));
    await tester.pumpAndSettle();
    expect(find.text('Google Calendar'), findsOneWidget);
    await tester.tap(find.text('Google Calendar'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Connect Google Calendar'));
    await tester.pumpAndSettle();
    expect(launchedUri.toString(), contains('accounts.google.com'));

    // Simulate callback completed on server, then refresh & sync.
    repo.google = const IntegrationStatusItem(
      provider: 'google_calendar',
      status: 'connected',
      externalAccountId: 'google-user-123',
    );
    await tester.tap(find.text('Refresh status'));
    await tester.pumpAndSettle();
    expect(find.text('google-user-123'), findsOneWidget);

    await tester.tap(find.text('Sync now'));
    await tester.pumpAndSettle();
    expect(repo.syncCalls, 1);
    expect(find.text('Synced 2 added · 1 updated · 0 removed.'), findsOneWidget);

    await tester.tap(find.text('Disconnect'));
    await tester.pumpAndSettle();
    expect(repo.google.status, 'disconnected');
    expect(tester.takeException(), isNull);
  });

  testWidgets('Settings Google Calendar connects read-only with a secret iCal link', (tester) async {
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
        child: MaterialApp(theme: AppTheme.light, home: const SettingsScreen()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Google Calendar'), 250, scrollable: find.byType(Scrollable).first);
    await tester.ensureVisible(find.text('Google Calendar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Google Calendar'));
    await tester.pumpAndSettle();

    const link = 'https://calendar.google.com/calendar/ical/me%40gmail.com/private-abc/basic.ics';
    await tester.enterText(find.byType(TextField), link);
    await tester.pump();
    await tester.ensureVisible(find.text('Connect with link'));
    await tester.tap(find.text('Connect with link'));
    await tester.pumpAndSettle();
    expect(repo.icalLinks.single, link);
    expect(find.textContaining('3 events imported'), findsOneWidget);
    expect(find.text('Sync now'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
