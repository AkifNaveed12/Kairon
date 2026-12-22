import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/routing/app_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_elevation.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../shared/widgets/async_states.dart';
import '../../../../shared/widgets/or_divider.dart';
import '../../../goals/data/goals_repository.dart';
import '../../../resources/presentation/resource_import_sheet.dart';
import '../../domain/onboarding_models.dart';
import '../controllers/onboarding_controller.dart';
import '../widgets/onboarding_scaffold.dart';

/// S08 — step 5: the material the user will learn from.
class ResourcesScreen extends ConsumerStatefulWidget {
  const ResourcesScreen({super.key});

  @override
  ConsumerState<ResourcesScreen> createState() => _ResourcesScreenState();
}

class _ResourcesScreenState extends ConsumerState<ResourcesScreen> {
  final _input = TextEditingController();
  final _inputFocus = FocusNode();
  ResourceType _type = ResourceType.course;

  @override
  void dispose() {
    _input.dispose();
    _inputFocus.dispose();
    super.dispose();
  }

  bool _saving = false;

  /// The goal new resources attach to: the roadmap's goal, else the first goal.
  GoalDraft? _targetGoal() {
    final onboarding = ref.read(onboardingControllerProvider);
    return onboarding.goals.where((g) => g.title == onboarding.roadmap?.goalTitle).firstOrNull ??
        onboarding.goals.firstOrNull;
  }

  /// Bulk-imports links (pasted, bookmarks, PDF or image) and lists every saved resource once.
  Future<void> _import() async {
    final result = await showResourceImportSheet(context, goalId: _targetGoal()?.id);
    if (!mounted || result == null) return;
    final controller = ref.read(onboardingControllerProvider.notifier);
    final listed = {for (final r in ref.read(onboardingControllerProvider).resources) ?r.id};
    for (final r in result.resources) {
      if (listed.contains(r.id)) continue;
      final url = r.url == null ? null : Uri.tryParse(r.url!);
      final type = ResourceType.values.where((t) => t.name == r.type).firstOrNull ?? ResourceType.website;
      controller.addResource(ResourceDraft(title: r.title, type: type, url: url, id: r.id));
    }
    ref.invalidate(goalsProvider);
    final saved = result.createdCount + result.linkedCount;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            'Imported $saved resource${saved == 1 ? '' : 's'}'
            '${result.linkedCount > 0 ? ' (${result.linkedCount} already saved)' : ''}.',
          ),
        ),
      );
  }

  /// Saves the resource linked to the roadmap's goal (or the first goal), then lists it.
  Future<void> _add() async {
    final text = _input.text.trim();
    if (text.isEmpty || text.length > ResourceDraft.maxInputLength || _saving) {
      _inputFocus.requestFocus();
      return;
    }
    var draft = ResourceDraft.fromInput(text, _type);
    final goal = _targetGoal();
    if (goal?.id != null) {
      setState(() => _saving = true);
      String? id;
      final ok = await runGuarded(context, () async {
        id = await ref.read(goalsProvider.notifier).addResource((
          title: draft.url == null ? draft.title : null,
          url: draft.url?.toString(),
          type: _type,
          goalId: goal!.id,
          stepId: null,
        ));
      });
      if (!mounted) return;
      setState(() => _saving = false);
      if (!ok) return;
      draft = draft.withId(id!);
    }
    ref.read(onboardingControllerProvider.notifier).addResource(draft);
    _input.clear();
  }

  Future<void> _remove(int index) async {
    final id = ref.read(onboardingControllerProvider).resources[index].id;
    if (id != null && !await runGuarded(context, () => ref.read(goalsProvider.notifier).deleteResource(id))) return;
    ref.read(onboardingControllerProvider.notifier).removeResourceAt(index);
  }

  @override
  Widget build(BuildContext context) {
    final draft = ref.watch(onboardingControllerProvider);
    final roadmapFor = draft.roadmap?.goalTitle;

    return OnboardingScaffold(
      step: 6,
      title: 'What will you use to get there?',
      intro: 'Add the resources you want to use with your roadmap. You can add them now or later.',
      aboveTitle: roadmapFor == null
          ? null
          : Align(
              alignment: Alignment.centerLeft,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 6),
                decoration: const BoxDecoration(color: AppColors.surfaceElevated, borderRadius: AppRadii.full),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Symbols.alt_route, size: 16, color: AppColors.accent),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        'For roadmap: $roadmapFor',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.labelLg.copyWith(color: AppColors.textSecondary),
                      ),
                    ),
                  ],
                ),
              ),
            ),
      content: [
        Container(
          padding: const EdgeInsets.all(AppSpacing.lg),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: AppRadii.lg,
            boxShadow: AppElevation.level2,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Add learning or reference resource', style: AppTypography.headlineSm),
              const SizedBox(height: AppSpacing.lg),
              Text('Resource title or URL', style: AppTypography.labelLg),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                controller: _input,
                focusNode: _inputFocus,
                maxLength: ResourceDraft.maxInputLength,
                buildCounter: (_, {required currentLength, required isFocused, required maxLength}) => null,
                keyboardType: TextInputType.url,
                textInputAction: TextInputAction.done,
                autocorrect: false,
                onSubmitted: (_) => _add(),
                style: AppTypography.bodyLg,
                decoration: const InputDecoration(hintText: 'e.g., Python Official Docs, Coursera ML, or textbook'),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text('Type', style: AppTypography.labelLg),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  for (final type in ResourceType.values)
                    _TypeChip(type: type, selected: type == _type, onTap: () => setState(() => _type = type)),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              FilledButton.tonalIcon(
                onPressed: _saving ? null : _add,
                icon: const Icon(Symbols.add, size: 20, color: AppColors.accent),
                label: const Text('Add resource'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(44),
                  shape: const RoundedRectangleBorder(borderRadius: AppRadii.sm),
                ),
              ),
              for (final (i, r) in draft.resources.indexed) ...[
                const SizedBox(height: AppSpacing.sm),
                ResourceRow(resource: r, onRemove: () => _remove(i)),
              ],
            ],
          ),
        ),
        const OrDivider(padding: EdgeInsets.symmetric(vertical: 20)),
        ImportCard(
          title: 'Import links or bookmarks',
          subtitle: 'Paste reading list, syllabus links, or PDF',
          onTap: _saving ? () {} : _import,
        ),
        const SizedBox(height: AppSpacing.lg),
        const OnboardingNote(
          text:
              'Resources provide the source material. Kairon uses them to estimate time and pace study blocks '
              'into your weekly schedule.',
        ),
      ],
      footer: [
        OnboardingContinueButton(
          label: 'Continue to my plan',
          onPressed: () => OnboardingScaffold.advance(context, AppRoutes.onboardingReview),
        ),
        const SizedBox(height: AppSpacing.xs),
        TextButton(
          onPressed: () => OnboardingScaffold.advance(context, AppRoutes.onboardingReview),
          child: const Text('Skip for now'),
        ),
        Text(
          'You can add, edit, or import resources anytime in your workspace.',
          textAlign: TextAlign.center,
          style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary),
        ),
      ],
    );
  }
}

class _TypeChip extends StatelessWidget {
  const _TypeChip({required this.type, required this.selected, required this.onTap});
  final ResourceType type;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? AppColors.accent : AppColors.surfaceElevated,
        borderRadius: AppRadii.full,
        child: InkWell(
          onTap: onTap,
          borderRadius: AppRadii.full,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.sm),
            child: Text(
              type.label,
              style: AppTypography.labelLg.copyWith(color: selected ? AppColors.onAccent : AppColors.textPrimary),
            ),
          ),
        ),
      ),
    );
  }
}

/// One resource: type icon well, title, "Type · host" (S08, S09).
class ResourceRow extends StatelessWidget {
  const ResourceRow({super.key, required this.resource, this.onRemove});
  final ResourceDraft resource;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final meta = [resource.type.label, ?resource.url?.host].join(' · ');
    return Container(
      padding: EdgeInsets.fromLTRB(AppSpacing.md, 10, onRemove == null ? AppSpacing.md : 0, 10),
      decoration: const BoxDecoration(color: AppColors.canvas, borderRadius: AppRadii.md),
      child: Row(
        children: [
          Icon(resource.type.icon, size: 22, color: AppColors.textSecondary),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(resource.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTypography.labelLg),
                Text(meta, style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary)),
              ],
            ),
          ),
          if (onRemove != null)
            IconButton(
              onPressed: onRemove,
              tooltip: 'Remove resource',
              icon: const Icon(Symbols.close, size: 18, color: AppColors.textTertiary),
            ),
        ],
      ),
    );
  }
}
