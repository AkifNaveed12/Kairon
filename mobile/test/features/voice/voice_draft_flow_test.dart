import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:kairon/core/theme/app_theme.dart';
import 'package:kairon/features/auth/data/auth_repository.dart';
import 'package:kairon/features/goals/data/goals_repository.dart';
import 'package:kairon/features/onboarding/domain/onboarding_models.dart';
import 'package:kairon/features/onboarding/presentation/controllers/onboarding_controller.dart';
import 'package:kairon/features/onboarding/presentation/screens/roadmap_screen.dart';
import 'package:kairon/features/voice/data/voice_recorder.dart';
import 'package:kairon/features/voice/data/voice_repository.dart';

import '../../support/fakes.dart';
import '../../support/fixture_goals.dart';

class _FakeRecorder implements VoiceRecorder {
  _FakeRecorder({this.allowPermission = true, this.silent = false});

  final bool silent;

  bool allowPermission;
  bool started = false;
  bool cancelled = false;

  @override
  Future<bool> hasPermission() async => allowPermission;

  @override
  Future<void> start() async {
    started = true;
  }

  @override
  Future<Uint8List> stop() async => encodeWavPcm16(
    // Speech-level samples (4000) unless simulating a muted mic (pure zeros).
    Uint8List.fromList(silent ? List.filled(3200, 0) : List.generate(3200, (i) => i.isEven ? 0xA0 : 0x0F)),
  );

  @override
  Future<void> cancel() async {
    cancelled = true;
  }

  @override
  Future<void> dispose() async {}
}

class _FakeVoiceRepository implements VoiceRepository {
  String lastTranscript = '';
  int transcribeCalls = 0;
  bool rejectedCalled = false;

  @override
  Future<String> transcribe(Uint8List audioBytes, {String filename = 'voice.wav', double? durationSeconds}) async {
    transcribeCalls++;
    return 'Start with FastAPI fundamentals, then Postgres, then deployment.';
  }

  @override
  Future<VoiceProposal> parseTranscript(String transcript, {String? goalId, String? contextHint}) async {
    lastTranscript = transcript;
    return const VoiceProposal(
      proposalId: 'prop-1',
      status: 'pending_confirmation',
      summary: 'Learn FastAPI in 3 stages',
      confidence: 0.92,
      needsClarification: false,
      intentType: 'roadmap_draft',
      title: 'FastAPI roadmap',
      description: 'Phase 1: FastAPI basics\nPhase 2: Postgres + SQLAlchemy\nPhase 3: Production deploy',
    );
  }

  @override
  Future<void> confirmProposal(String proposalId, {String? title, String? description, String? goalId}) async {}

  @override
  Future<void> rejectProposal(String proposalId) async {
    rejectedCalled = true;
  }
}

class _SeededOnboardingController extends OnboardingController {
  @override
  OnboardingDraft build() => const OnboardingDraft(
    domains: {LifeDomain.learning},
    goals: [GoalDraft(id: 'g1', title: 'Master FastAPI', priority: GoalPriority.high)],
  );
}

Widget _wrapS07({required VoiceRecorder recorder, required VoiceRepository repo}) {
  final router = GoRouter(
    initialLocation: '/roadmap',
    routes: [
      GoRoute(path: '/roadmap', builder: (_, _) => const RoadmapScreen()),
      GoRoute(path: '/onboarding/resources', builder: (_, _) => const Scaffold(body: Text('Next'))),
    ],
  );
  return ProviderScope(
    overrides: [
      onboardingControllerProvider.overrideWith(_SeededOnboardingController.new),
      authRepositoryProvider.overrideWithValue(FakeAuthRepository(signedInAs: signedInUser)),
      goalsRepositoryProvider.overrideWithValue(FixtureGoalsRepository()),
      voiceRecorderFactoryProvider.overrideWithValue(() => recorder),
      voiceRepositoryProvider.overrideWithValue(repo),
    ],
    child: MaterialApp.router(
      theme: AppTheme.light,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.3)),
        child: child!,
      ),
      routerConfig: router,
    ),
  );
}

void main() {
  testWidgets('S07 Voice draft completes Idle → Listening → Processing → Preview → Confirm at 360dp @ 1.3x', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(360, 780));
    final recorder = _FakeRecorder(allowPermission: true);
    final repo = _FakeVoiceRepository();

    await tester.pumpWidget(_wrapS07(recorder: recorder, repo: repo));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(FilledButton, 'Voice draft'));
    await tester.pumpAndSettle();
    expect(find.text('Start speaking'), findsOneWidget);

    await tester.tap(find.text('Start speaking'));
    await tester.pump();
    expect(recorder.started, isTrue);
    expect(find.textContaining('Listening…'), findsOneWidget);

    await tester.tap(find.text('Done speaking'));
    await tester.pumpAndSettle();

    expect(find.text('Roadmap draft'), findsOneWidget);
    expect(find.text('Use this draft'), findsOneWidget);
    expect(repo.lastTranscript, contains('FastAPI'));

    await tester.tap(find.text('Use this draft'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Phase 1: FastAPI basics'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('S07 Voice draft recovers gracefully from mic permission denial to typing fallback', (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 780));
    final recorder = _FakeRecorder(allowPermission: false);
    final repo = _FakeVoiceRepository();

    await tester.pumpWidget(_wrapS07(recorder: recorder, repo: repo));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(FilledButton, 'Voice draft'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start speaking'));
    await tester.pumpAndSettle();

    expect(find.text('Microphone permission denied'), findsOneWidget);
    await tester.tap(find.text('Type draft instead'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).last, 'Study FastAPI for 4 weeks');
    await tester.tap(find.text('Structure draft'));
    await tester.pumpAndSettle();

    expect(repo.lastTranscript, 'Study FastAPI for 4 weeks');
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();
    expect(repo.rejectedCalled, isTrue);
    expect(tester.takeException(), isNull);
  });

  test('isSilentPcm16Wav flags muted-mic clips and passes speech', () {
    expect(isSilentPcm16Wav(encodeWavPcm16(Uint8List(3200))), isTrue);
    expect(isSilentPcm16Wav(encodeWavPcm16(Uint8List(0))), isTrue);
    final faint = Uint8List.fromList(List.generate(3200, (i) => i.isEven ? 40 : 0)); // peak 40
    expect(isSilentPcm16Wav(encodeWavPcm16(faint)), isTrue);
    final speech = Uint8List.fromList(List.generate(3200, (i) => i.isEven ? 0xA0 : 0x0F)); // 4000
    expect(isSilentPcm16Wav(encodeWavPcm16(speech)), isFalse);
  });

  testWidgets('a silent recording shows a microphone hint and is never uploaded', (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 780));
    final repo = _FakeVoiceRepository();
    await tester.pumpWidget(_wrapS07(recorder: _FakeRecorder(silent: true), repo: repo));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(FilledButton, 'Voice draft'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start speaking'));
    await tester.pump();
    await tester.tap(find.text('Done speaking'));
    await tester.pumpAndSettle();

    expect(find.textContaining('didn’t pick up any sound'), findsOneWidget);
    expect(find.text('Start speaking'), findsOneWidget);
    expect(repo.transcribeCalls, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('closing the sheet on the typed path never reads ref after unmount', (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 780));
    await tester.pumpWidget(_wrapS07(recorder: _FakeRecorder(), repo: _FakeVoiceRepository()));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(FilledButton, 'Voice draft'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Type instead'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();

    expect(find.text('Structure draft'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
