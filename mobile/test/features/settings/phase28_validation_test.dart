import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kairon/core/theme/app_theme.dart';
import 'package:kairon/features/analytics/data/analytics_repository.dart';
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

class _FlakyPersonalizationRepo extends FakePersonalizationRepository {
  bool shouldFail = true;

  @override
  Future<PersonalizationState> fetch() async {
    if (shouldFail) throw Exception('offline');
    return super.fetch();
  }
}

class _FlakyAnalyticsRepo extends FakeAnalyticsRepository {
  bool shouldFail = true;

  @override
  Future<AnalyticsOverview> fetchOverview({int days = 7}) async {
    if (shouldFail) throw Exception('timeout');
    return super.fetchOverview(days: days);
  }
}

void main() {
  for (final width in const [360.0, 412.0]) {
    testWidgets('Phase 28 gate: Settings & sheets handle 1.3x text, reduced motion, and error recovery @ ${width}dp', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final semantics = tester.ensureSemantics();

      final flakyPersonalization = _FlakyPersonalizationRepo();
      final flakyAnalytics = _FlakyAnalyticsRepo();

      await tester.pumpWidget(
        ProviderScope(
          retry: (_, _) => null,
          overrides: [
            authRepositoryProvider.overrideWithValue(FakeAuthRepository(signedInAs: signedInUser)),
            profileRepositoryProvider.overrideWithValue(FakeProfileRepository(onboardingCompleted: true)),
            goalsRepositoryProvider.overrideWithValue(FixtureGoalsRepository()),
            planRepositoryProvider.overrideWithValue(FixturePlanRepository(stageDelay: Duration.zero)),
            integrationsRepositoryProvider.overrideWithValue(FakeIntegrationsRepository()),
            analyticsRepositoryProvider.overrideWithValue(flakyAnalytics),
            personalizationRepositoryProvider.overrideWithValue(flakyPersonalization),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const SettingsScreen(),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: const TextScaler.linear(1.3),
                disableAnimations: true,
              ),
              child: child!,
            ),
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
      expect(find.text('Couldn’t load personalization insights.'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);

      flakyPersonalization.shouldFail = false;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('Learn from session habits'), findsOneWidget);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Progress & analytics'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.text('Progress & analytics'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Progress & analytics'));
      await tester.pumpAndSettle();
      expect(find.text('Couldn’t load analytics right now.'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);

      flakyAnalytics.shouldFail = false;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('Schedule adherence'), findsOneWidget);
      expect(tester.takeException(), isNull);
      semantics.dispose();
    });
  }
}
