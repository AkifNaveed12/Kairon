import 'package:go_router/go_router.dart';

import '../../features/auth/presentation/screens/auth_screen.dart';
import '../../features/auth/presentation/screens/splash_screen.dart';
import '../../features/auth/presentation/screens/welcome_screen.dart';
import '../../features/onboarding/presentation/screens/domains_screen.dart';
import '../../features/onboarding/presentation/screens/goals_screen.dart';
import '../../features/onboarding/presentation/screens/timetable_screen.dart';

/// Route paths from DESIGN.md §14.
abstract final class AppRoutes {
  static const splash = '/splash';
  static const welcome = '/welcome';
  static const auth = '/auth';
  static const onboardingDomains = '/onboarding/domains';
  static const onboardingTimetable = '/onboarding/timetable';
  static const onboardingGoals = '/onboarding/goals';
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
  ],
);
