import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../app/workspace_shell.dart';
import '../../features/auth/presentation/screens/auth_screen.dart';
import '../../features/auth/presentation/screens/splash_screen.dart';
import '../../features/auth/presentation/screens/welcome_screen.dart';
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
import '../../features/onboarding/presentation/screens/timetable_screen.dart';
import '../../features/plan/domain/plan_models.dart';
import '../../features/plan/presentation/screens/plan_screen.dart';
import '../../features/tasks/presentation/screens/task_detail_screen.dart';
import '../../features/today/presentation/screens/today_screen.dart';

/// Route paths from DESIGN.md §14.
abstract final class AppRoutes {
  static const splash = '/splash';
  static const welcome = '/welcome';
  static const auth = '/auth';
  static const onboardingDomains = '/onboarding/domains';
  static const onboardingTimetable = '/onboarding/timetable';
  static const onboardingGoals = '/onboarding/goals';
  static const onboardingRoadmap = '/onboarding/roadmap';
  static const onboardingResources = '/onboarding/resources';
  static const onboardingReview = '/onboarding/review';
  static const onboardingGenerating = '/onboarding/generating';
  static const onboardingPlanReview = '/onboarding/plan-review';

  static const today = '/today';
  static const plan = '/plan';
  static const goals = '/goals';
  static const resources = '/resources';
  static const settings = '/settings';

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

final appRouter = GoRouter(
  navigatorKey: _rootNavigatorKey,
  initialLocation: AppRoutes.splash,
  routes: [
    GoRoute(path: AppRoutes.splash, builder: (_, _) => const SplashScreen()),
    GoRoute(path: AppRoutes.welcome, builder: (_, _) => const WelcomeScreen()),
    GoRoute(path: AppRoutes.auth, builder: (_, _) => const AuthScreen()),
    GoRoute(path: AppRoutes.onboardingDomains, builder: (_, _) => const DomainsScreen()),
    GoRoute(path: AppRoutes.onboardingTimetable, builder: (_, _) => const TimetableScreen()),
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
              builder: (_, state) => PlanScreen(
                initialHorizon: PlanHorizon.fromParam(state.uri.queryParameters['horizon']),
              ),
              routes: [_taskSubroute()],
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
          routes: [
            GoRoute(
              path: AppRoutes.resources,
              builder: (_, _) => const Wave2TabPlaceholder(
                tab: WorkspaceTab.resources,
                description: 'Resource library & filters land in Wave 2.',
              ),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: AppRoutes.settings,
              builder: (_, _) => const Wave2TabPlaceholder(
                tab: WorkspaceTab.settings,
                description: 'Account, planning preferences, and integrations land in Wave 2.',
              ),
            ),
          ],
        ),
      ],
    ),
    GoRoute(
      path: '/tasks/:taskId',
      redirect: (_, state) => AppRoutes.taskDetailPath(state.pathParameters['taskId']!),
    ),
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
        elapsed: state.extra is Duration ? state.extra! as Duration : null,
      ),
    ),
  ],
);
