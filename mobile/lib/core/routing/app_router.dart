import 'package:go_router/go_router.dart';

import '../../features/auth/presentation/screens/auth_screen.dart';
import '../../features/auth/presentation/screens/splash_screen.dart';
import '../../features/auth/presentation/screens/welcome_screen.dart';
import '../../features/onboarding/presentation/screens/domains_screen.dart';
import '../../features/onboarding/presentation/screens/generating_screen.dart';
import '../../features/onboarding/presentation/screens/goals_screen.dart';
import '../../features/onboarding/presentation/screens/plan_review_screen.dart';
import '../../features/onboarding/presentation/screens/resources_screen.dart';
import '../../features/onboarding/presentation/screens/review_screen.dart';
import '../../features/onboarding/presentation/screens/roadmap_screen.dart';
import '../../features/onboarding/presentation/screens/timetable_screen.dart';
import '../../features/plan/domain/plan_models.dart';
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
}

final appRouter = GoRouter(
  initialLocation: AppRoutes.splash,
  routes: [
    GoRoute(path: AppRoutes.splash, builder: (_, _) => const SplashScreen()),
    GoRoute(path: AppRoutes.welcome, builder: (_, _) => const WelcomeScreen()),
    GoRoute(path: AppRoutes.auth, builder: (_, _) => const AuthScreen()),
    GoRoute(path: AppRoutes.onboardingDomains, builder: (_, _) => const DomainsScreen()),
    GoRoute(path: AppRoutes.onboardingTimetable, builder: (_, _) => const TimetableScreen()),
    GoRoute(path: AppRoutes.onboardingGoals, builder: (_, _) => const GoalsScreen()),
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
    GoRoute(path: AppRoutes.today, builder: (_, _) => const TodayScreen()),
  ],
);
