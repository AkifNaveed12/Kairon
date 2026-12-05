import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:kairon/core/theme/app_theme.dart';
import 'package:kairon/features/goals/data/goals_repository.dart';
import 'package:kairon/features/onboarding/domain/onboarding_models.dart';
import 'package:kairon/features/onboarding/presentation/controllers/onboarding_controller.dart';
import 'package:kairon/features/onboarding/presentation/screens/roadmap_screen.dart';
import 'package:kairon/features/roadmaps/data/roadmap_ai_repository.dart';
import 'package:kairon/features/schedule/data/timetable_import_repository.dart';

import '../../support/fixture_goals.dart';

class _FakeRoadmapAiRepo implements RoadmapAiRepository {
  bool rejected = false;
  List<String>? confirmedRefs;

  @override
  Future<RoadmapProposal> extractRoadmap({
    String? goalId,
    String? goal,
    String? text,
    String? sourceUrl,
    PickedTimetableFile? file,
  }) async => RoadmapProposal(
    proposalId: 'prop-14',
    status: 'pending_confirmation',
    summary: 'Structured 3-step FastAPI learning roadmap',
    confidence: 0.91,
    needsClarification: true,
    clarificationQuestion: 'Should we include deployment basics too?',
    title: 'FastAPI Mastery',
    description: 'Learn routing, Pydantic validation, and async Postgres.',
    goalId: goalId,
    items: const [
      ProposedRoadmapItem(ref: 's1', title: 'Stage 1: Core API', estimatedMinutes: 120),
      ProposedRoadmapItem(ref: 's2', parentRef: 's1', title: 'Pydantic Models', estimatedMinutes: 60),
      ProposedRoadmapItem(
        ref: 's3',
        parentRef: 's1',
        title: 'Async Postgres',
        estimatedMinutes: 90,
        dependsOn: ['s2'],
      ),
    ],
    resources: const [
      ProposedRoadmapResource(title: 'FastAPI Docs', url: 'https://fastapi.tiangolo.com/', type: 'docs'),
    ],
  );

  @override
  Future<RoadmapApplyResult> confirmProposal({
    required String proposalId,
    required String title,
    String? description,
    String? goalId,
    String? goalTitle,
    required List<String> selectedRefs,
  }) async {
    confirmedRefs = selectedRefs;
    return RoadmapApplyResult(
      roadmapId: 'rm-14',
      goalId: goalId ?? 'goal-1',
      title: title,
      description: description ?? 'Learn routing, Pydantic validation, and async Postgres.',
      createdItems: selectedRefs.length,
    );
  }

  @override
  Future<void> rejectProposal(String proposalId) async {
    rejected = true;
  }
}

class _SeededGoalsController extends OnboardingController {
  @override
  OnboardingDraft build() => const OnboardingDraft(
    goals: [GoalDraft(id: 'goal-1', title: 'Master FastAPI', priority: GoalPriority.high)],
  );
}

void main() {
  testWidgets('S07 AI arranges into stages opens proposal review, filters steps, confirms cleanly at 360dp @ 1.3x', (
    tester,
  ) async {
    final repo = _FakeRoadmapAiRepo();
    final fakeGoals = FixtureGoalsRepository();

    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final router = GoRouter(
      initialLocation: '/onboarding/roadmap',
      routes: [
        GoRoute(path: '/onboarding/roadmap', builder: (_, _) => const RoadmapScreen()),
        GoRoute(
          path: '/onboarding/resources',
          builder: (_, _) => const Scaffold(body: Text('Resources Step')),
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          roadmapAiRepositoryProvider.overrideWithValue(repo),
          goalsRepositoryProvider.overrideWithValue(fakeGoals),
          onboardingControllerProvider.overrideWith(_SeededGoalsController.new),
        ],
        child: MaterialApp.router(
          theme: AppTheme.light,
          routerConfig: router,
          builder: (context, child) =>
              MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.3)), child: child!),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, 'Teach me FastAPI routing and async Postgres');
    await tester.pump();

    await tester.tap(find.text('AI arranges into stages'));
    await tester.pumpAndSettle();

    expect(find.text('AI roadmap proposal'), findsOneWidget);
    expect(find.text('Stage 1: Core API'), findsOneWidget);
    expect(find.text('Async Postgres'), findsOneWidget);
    expect(find.text('Should we include deployment basics too?'), findsOneWidget);

    // Deselect one optional child step before confirming.
    await tester.tap(find.text('Async Postgres'));
    await tester.pump();
    await tester.tap(find.text('Apply 2 stages'));
    await tester.pumpAndSettle();

    expect(repo.confirmedRefs, ['s1', 's2']);
    expect(find.text('Learn routing, Pydantic validation, and async Postgres.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
