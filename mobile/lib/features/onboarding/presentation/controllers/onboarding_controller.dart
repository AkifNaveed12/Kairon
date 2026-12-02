import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/onboarding_models.dart';

final onboardingControllerProvider = NotifierProvider<OnboardingController, OnboardingDraft>(OnboardingController.new);

class OnboardingController extends Notifier<OnboardingDraft> {
  @override
  OnboardingDraft build() => const OnboardingDraft();

  void toggleDomain(LifeDomain domain) {
    final next = {...state.domains};
    if (!next.remove(domain)) next.add(domain);
    state = state.copyWith(domains: next);
  }

  /// Returns false when the title is empty after trimming.
  bool addGoal(GoalDraft goal) {
    final title = goal.title.trim();
    if (title.isEmpty) return false;
    final clean = GoalDraft(
      title: title.length > GoalDraft.maxTitleLength ? title.substring(0, GoalDraft.maxTitleLength) : title,
      category: goal.category,
      targetDate: goal.targetDate,
      priority: goal.priority,
    );
    state = state.copyWith(goals: [...state.goals, clean]);
    return true;
  }

  void removeGoalAt(int index) {
    state = state.copyWith(goals: [...state.goals]..removeAt(index));
  }
}
