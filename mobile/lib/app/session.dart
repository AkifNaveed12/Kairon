import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/sync/sync_controller.dart';
import '../features/analytics/data/analytics_repository.dart';
import '../features/auth/data/auth_repository.dart';
import '../features/goals/data/goals_repository.dart';
import '../features/goals/data/weekly_targets_repository.dart';
import '../features/onboarding/presentation/controllers/onboarding_controller.dart';
import '../features/personalization/data/personalization_repository.dart';
import '../features/plan/data/plan_repository.dart';
import '../features/profile/data/profile_repository.dart';
import '../features/settings/data/integrations_repository.dart';
import '../features/tasks/data/task_repository.dart';

/// Ends the session and drops every piece of user data held in memory and local cache,
/// so the next account on this device starts clean (`planning.md` §26).
Future<void> endSession(WidgetRef ref, {bool deleteAccount = false}) async {
  await ref.read(syncControllerProvider.notifier).clearAll();
  final auth = ref.read(authControllerProvider.notifier);
  await (deleteAccount ? auth.deleteAccount() : auth.signOut());
  ref
    ..invalidate(onboardingControllerProvider)
    ..invalidate(profileProvider)
    ..invalidate(personalizationProvider)
    ..invalidate(analyticsOverviewProvider)
    ..invalidate(integrationsProvider)
    ..invalidate(goalsProvider)
    ..invalidate(weeklyTargetsProvider)
    ..invalidate(tasksProvider)
    ..invalidate(todayPlanProvider)
    ..invalidate(weekPlanProvider)
    ..invalidate(scheduleChangesProvider);
}
