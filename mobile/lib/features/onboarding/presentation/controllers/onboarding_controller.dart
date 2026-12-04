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
      id: goal.id,
    );
    state = state.copyWith(goals: [...state.goals, clean]);
    return true;
  }

  void removeGoalAt(int index) {
    state = state.copyWith(goals: [...state.goals]..removeAt(index));
  }

  /// Returns false when the description is empty after trimming.
  bool setRoadmap({required String description, String? goalTitle, String? id}) {
    final text = description.trim();
    if (text.isEmpty) return false;
    state = state.copyWith(
      roadmap: RoadmapDraft(
        description: text.length > RoadmapDraft.maxDescriptionLength
            ? text.substring(0, RoadmapDraft.maxDescriptionLength)
            : text,
        goalTitle: goalTitle,
        id: id,
      ),
    );
    return true;
  }

  /// Returns false when the input is empty or too long.
  bool addResource(String input, ResourceType type) {
    final text = input.trim();
    if (text.isEmpty || text.length > ResourceDraft.maxInputLength) return false;
    state = state.copyWith(resources: [...state.resources, ResourceDraft.fromInput(text, type)]);
    return true;
  }

  void removeResourceAt(int index) {
    state = state.copyWith(resources: [...state.resources]..removeAt(index));
  }
}
