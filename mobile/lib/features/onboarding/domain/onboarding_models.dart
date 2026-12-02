import 'package:flutter/widgets.dart';
import 'package:material_symbols_icons/symbols.dart';

/// Generic life domains (IDEA.md §3.1 — never assume one kind of user).
enum LifeDomain {
  studies('University / Studies', 'Studies', 'Classes & exams', Symbols.school),
  learning('Learning', 'Learning', 'Skills & courses', Symbols.menu_book),
  work('Work', 'Work', 'Career & roles', Symbols.work),
  personal('Personal', 'Personal', 'Life & routines', Symbols.person),
  fitness('Fitness', 'Fitness', 'Health & vitality', Symbols.favorite),
  projects('Projects', 'Projects', 'Side quests', Symbols.folder_open);

  const LifeDomain(this.label, this.shortLabel, this.description, this.icon);

  final String label;
  final String shortLabel;
  final String description;
  final IconData icon;
}

enum GoalPriority {
  low('Low priority'),
  normal('Normal priority'),
  high('High priority');

  const GoalPriority(this.label);
  final String label;
}

@immutable
class GoalDraft {
  const GoalDraft({required this.title, this.category, this.targetDate, this.priority = GoalPriority.normal});

  static const maxTitleLength = 120;

  final String title;
  final LifeDomain? category;
  final DateTime? targetDate;
  final GoalPriority priority;
}

/// Everything collected during onboarding, held client-side until the
/// backend onboarding API exists (PLANNING.md Phase 2+).
@immutable
class OnboardingDraft {
  const OnboardingDraft({this.domains = const {}, this.goals = const []});

  final Set<LifeDomain> domains;
  final List<GoalDraft> goals;

  OnboardingDraft copyWith({Set<LifeDomain>? domains, List<GoalDraft>? goals}) =>
      OnboardingDraft(domains: domains ?? this.domains, goals: goals ?? this.goals);
}
