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
  const GoalDraft({
    required this.title,
    this.category,
    this.targetDate,
    this.priority = GoalPriority.normal,
    this.id,
    this.weeklyTargetMinutes,
  });

  static const maxTitleLength = 120;

  /// Server id once saved (planning.md Phase 3); null for a draft that isn't persisted.
  final String? id;
  final String title;
  final LifeDomain? category;
  final DateTime? targetDate;
  final GoalPriority priority;
  final int? weeklyTargetMinutes;
}

/// A path toward one goal, described in the user's own words. The backend
/// (AI + validation + user confirmation) turns it into stages later.
@immutable
class RoadmapDraft {
  const RoadmapDraft({required this.description, this.goalTitle, this.id});

  static const maxDescriptionLength = 400;

  /// Server id once saved (planning.md Phase 4).
  final String? id;
  final String description;
  final String? goalTitle;
}

enum ResourceType {
  course('Course', Symbols.laptop_chromebook),
  book('Book', Symbols.auto_stories),
  docs('Docs', Symbols.menu_book),
  video('Video', Symbols.play_circle),
  website('Website', Symbols.language),
  article('Article', Symbols.article);

  const ResourceType(this.label, this.icon);
  final String label;
  final IconData icon;
}

@immutable
class ResourceDraft {
  const ResourceDraft({required this.title, required this.type, this.url, this.id});

  static const maxInputLength = 300;

  /// Splits user input into a title and, only for http(s), a link.
  /// Any other scheme (javascript:, file:, intent:) stays plain text and is never opened.
  factory ResourceDraft.fromInput(String input, ResourceType type) {
    final text = input.trim();
    final uri = Uri.tryParse(text);
    final isLink = uri != null && (uri.scheme == 'https' || uri.scheme == 'http') && uri.host.isNotEmpty;
    return ResourceDraft(title: isLink ? uri.host : text, type: type, url: isLink ? uri : null);
  }

  /// Server id once saved (planning.md Phase 5).
  final String? id;
  final String title;
  final ResourceType type;
  final Uri? url;

  ResourceDraft withId(String id) => ResourceDraft(title: title, type: type, url: url, id: id);
}

/// Everything collected during onboarding, held client-side until the
/// backend onboarding API exists (PLANNING.md Phase 2+).
@immutable
class OnboardingDraft {
  const OnboardingDraft({this.domains = const {}, this.goals = const [], this.roadmap, this.resources = const []});

  final Set<LifeDomain> domains;
  final List<GoalDraft> goals;
  final RoadmapDraft? roadmap;
  final List<ResourceDraft> resources;

  OnboardingDraft copyWith({
    Set<LifeDomain>? domains,
    List<GoalDraft>? goals,
    RoadmapDraft? roadmap,
    List<ResourceDraft>? resources,
  }) => OnboardingDraft(
    domains: domains ?? this.domains,
    goals: goals ?? this.goals,
    roadmap: roadmap ?? this.roadmap,
    resources: resources ?? this.resources,
  );
}
