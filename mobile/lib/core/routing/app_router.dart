import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/workspace_shell.dart';
import '../../features/auth/data/auth_repository.dart';
import '../../features/auth/presentation/screens/auth_screen.dart';
import '../../features/auth/presentation/screens/email_auth_screen.dart';
import '../../features/auth/presentation/screens/splash_screen.dart';
import '../../features/auth/presentation/screens/welcome_screen.dart';
import '../../features/focus_session/domain/focus_models.dart';
import '../../features/focus_session/presentation/screens/focus_mode_screen.dart';
import '../../features/focus_session/presentation/screens/session_summary_screen.dart';
import '../../features/goals/presentation/screens/goal_detail_screen.dart';
import '../../features/goals/presentation/screens/goals_screen.dart';
import '../../features/goals/presentation/screens/step_detail_screen.dart';
import '../../features/onboarding/presentation/screens/domains_screen.dart';
import '../../features/onboarding/presentation/screens/generating_screen.dart';
import '../../features/onboarding/presentation/screens/goals_screen.dart' as onboarding_goals;
import '../../features/onboarding/presentation/screens/plan_review_screen.dart';
import '../../features/onboarding/presentation/screens/resources_screen.dart';
import '../../features/onboarding/presentation/screens/review_screen.dart';
import '../../features/onboarding/presentation/screens/roadmap_screen.dart';
import '../../features/onboarding/presentation/screens/routine_screen.dart';
import '../../features/onboarding/presentation/screens/timetable_screen.dart';
import '../../features/plan/domain/plan_models.dart';
import '../../features/plan/presentation/screens/plan_screen.dart';
import '../../features/plan/presentation/screens/timetable_chart_screen.dart';
import '../../features/resources/presentation/screens/resource_library_screen.dart';
import '../../features/settings/presentation/screens/settings_screen.dart';
import '../../features/profile/presentation/edit_profile_screen.dart';
import '../../features/settings/presentation/screens/legal_screen.dart';
import '../../features/tasks/presentation/screens/task_detail_screen.dart';
import '../../features/today/presentation/screens/today_screen.dart';

/// Route paths from DESIGN.md §14.
abstract final class AppRoutes {
  static const splash = '/splash';
  static const welcome = '/welcome';
  static const auth = '/auth';
  static const emailAuth = '/auth/email';
  static const onboardingDomains = '/onboarding/domains';
  static const onboardingTimetable = '/onboarding/timetable';
  static const onboardingRoutine = '/onboarding/routine';
  static const onboardingGoals = '/onboarding/goals';
  static const onboardingRoadmap = '/onboarding/roadmap';
  static const onboardingResources = '/onboarding/resources';
  static const onboardingReview = '/onboarding/review';
  static const onboardingGenerating = '/onboarding/generating';
  static const onboardingPlanReview = '/onboarding/plan-review';

  static const today = '/today';
  static const plan = '/plan';
  static const timetable = '/plan/timetable';
  static const goals = '/goals';
  static const resources = '/resources';
  static const settings = '/settings';
  static const editProfile = '/settings/profile';
  static const privacy = '/settings/privacy';
  static const terms = '/settings/terms';

  static String goalDetailPath(String goalId) => '/goals/$goalId';
  static String stepDetailPath(String goalId, String stepId) => '/goals/$goalId/steps/$stepId';
  static String taskDetailPath(String taskId, {String branchPrefix = '/goals'}) => '$branchPrefix/tasks/$taskId';
  static String focusPath(String sessionId) => '/focus/$sessionId';
  static String sessionSummaryPath(String sessionId) => '/sessions/$sessionId/summary';
}

final _rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');

GoRoute _taskSubroute() => GoRoute(
  path: 'tasks/:taskId',
  builder: (_, state) => TaskDetailScreen(taskId: state.pathParameters['taskId']!),
);

const _signInRoutes = {AppRoutes.welcome, AppRoutes.auth, AppRoutes.emailAuth};

/// Signed out → only Splash and the sign-in screens. Signed in on a sign-in screen → Splash, which picks
/// onboarding vs Today from the profile (one decision point).
String? _authRedirect(bool signedIn, String location) {
  if (!signedIn) return location == AppRoutes.splash || _signInRoutes.contains(location) ? null : AppRoutes.welcome;
  return _signInRoutes.contains(location) ? AppRoutes.splash : null;
}

final appRouterProvider = Provider<GoRouter>((ref) {
  final signedIn = ValueNotifier(ref.read(authControllerProvider) != null);
  ref.listen(authControllerProvider, (_, user) => signedIn.value = user != null);
  final router = _buildRouter(signedIn);
  ref.onDispose(() {
    router.dispose();
    signedIn.dispose();
  });
  return router;
});

GoRouter _buildRouter(ValueListenable<bool> signedIn) => GoRouter(
  navigatorKey: _rootNavigatorKey,
  initialLocation: AppRoutes.splash,
  refreshListenable: signedIn,
  redirect: (_, state) => _authRedirect(signedIn.value, state.matchedLocation),
  routes: [
    GoRoute(path: AppRoutes.splash, builder: (_, _) => const SplashScreen()),
    GoRoute(path: AppRoutes.welcome, builder: (_, _) => const WelcomeScreen()),
    GoRoute(path: AppRoutes.auth, builder: (_, _) => const AuthScreen()),
    GoRoute(
      path: AppRoutes.emailAuth,
      builder: (_, state) => EmailAuthScreen(signUp: state.uri.queryParameters['mode'] == 'signup'),
    ),
    GoRoute(path: AppRoutes.onboardingDomains, builder: (_, _) => const DomainsScreen()),
    GoRoute(path: AppRoutes.onboardingTimetable, builder: (_, _) => const TimetableScreen()),
    GoRoute(path: AppRoutes.onboardingRoutine, builder: (_, _) => const RoutineScreen()),
    GoRoute(path: AppRoutes.onboardingGoals, builder: (_, _) => const onboarding_goals.GoalsScreen()),
    GoRoute(path: AppRoutes.onboardingRoadmap, builder: (_, _) => const RoadmapScreen()),
    GoRoute(path: AppRoutes.onboardingResources, builder: (_, _) => const ResourcesScreen()),
    GoRoute(path: AppRoutes.onboardingReview, builder: (_, _) => const ReviewScreen()),
    GoRoute(path: AppRoutes.onboardingGenerating, builder: (_, _) => const GeneratingScreen()),
    GoRoute(
      path: AppRoutes.onboardingPlanReview,
      // The plan arrives in memory from S10; without it (e.g. a cold deep link) restart generation.
      redirect: (_, state) => state.extra is WeekPlan ? null : AppRoutes.onboardingReview,
      builder: (_, state) => PlanReviewScreen(plan: state.extra! as WeekPlan),
    ),
    StatefulShellRoute.indexedStack(
      builder: (_, _, navigationShell) => WorkspaceShell(navigationShell: navigationShell),
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: AppRoutes.today,
              builder: (_, state) => TodayScreen(changed: state.uri.queryParameters['changed'] == '1'),
              routes: [_taskSubroute()],
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: AppRoutes.plan,
              builder: (_, state) =>
                  PlanScreen(initialHorizon: PlanHorizon.fromParam(state.uri.queryParameters['horizon'])),
              routes: [
                _taskSubroute(),
                GoRoute(path: 'timetable', builder: (_, _) => const TimetableChartScreen()),
              ],
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: AppRoutes.goals,
              builder: (_, _) => const GoalsScreen(),
              routes: [
                _taskSubroute(),
                GoRoute(
                  path: ':goalId',
                  builder: (_, state) => GoalDetailScreen(goalId: state.pathParameters['goalId']!),
                  routes: [
                    GoRoute(
                      path: 'steps/:stepId',
                      builder: (_, state) => StepDetailScreen(
                        goalId: state.pathParameters['goalId']!,
                        stepId: state.pathParameters['stepId']!,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [GoRoute(path: AppRoutes.resources, builder: (_, _) => const ResourceLibraryScreen())],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: AppRoutes.settings,
              builder: (_, _) => const SettingsScreen(),
              routes: [
                GoRoute(path: 'profile', builder: (_, _) => const EditProfileScreen()),
                GoRoute(
                  path: 'privacy',
                  builder: (_, _) => const LegalScreen(page: LegalPage.privacy),
                ),
                GoRoute(
                  path: 'terms',
                  builder: (_, _) => const LegalScreen(page: LegalPage.terms),
                ),
              ],
            ),
          ],
        ),
      ],
    ),
    GoRoute(path: '/tasks/:taskId', redirect: (_, state) => AppRoutes.taskDetailPath(state.pathParameters['taskId']!)),
    GoRoute(
      path: '/focus/:sessionId',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (_, state) => FocusModeScreen(sessionId: state.pathParameters['sessionId']!),
    ),
    GoRoute(
      path: '/sessions/:sessionId/summary',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (_, state) => SessionSummaryScreen(
        sessionId: state.pathParameters['sessionId']!,
        finishResult: state.extra is FocusFinishResult ? state.extra! as FocusFinishResult : null,
      ),
    ),
  ],
);
