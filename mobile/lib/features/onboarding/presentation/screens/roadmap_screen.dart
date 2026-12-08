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
import '../../../roadmaps/presentation/roadmap_proposal_sheet.dart';
import '../../../voice/presentation/widgets/voice_draft_sheet.dart';
import '../../domain/onboarding_models.dart';
import '../controllers/onboarding_controller.dart';
import '../widgets/roadmap_builder_sheet.dart';
import '../widgets/onboarding_scaffold.dart';

/// S07 — step 4: how the user wants to reach a goal.
class RoadmapScreen extends ConsumerStatefulWidget {
  const RoadmapScreen({super.key});

  @override
  ConsumerState<RoadmapScreen> createState() => _RoadmapScreenState();
}

class _RoadmapScreenState extends ConsumerState<RoadmapScreen> {
  late final _draft = ref.read(onboardingControllerProvider);
  late final _description = TextEditingController(text: _draft.roadmap?.description);
  late String? _goalTitle = _draft.roadmap?.goalTitle ?? _draft.goals.firstOrNull?.title;

  @override
  void dispose() {
    _description.dispose();
    super.dispose();
  }

  bool _saving = false;
  String? _aiRoadmapId;

  Future<void> _openVoiceDraft() async {
    final goal = ref.read(onboardingControllerProvider).goals.where((g) => g.title == _goalTitle).firstOrNull;
    final draft = await showVoiceDraftSheet(context, goalId: goal?.id, contextHint: 'roadmap_draft');
    if (!mounted || draft == null) return;
    final text = draft.description.trim();
    _description.text = text.length > RoadmapDraft.maxDescriptionLength
        ? text.substring(0, RoadmapDraft.maxDescriptionLength)
        : text;
    _description.selection = TextSelection.collapsed(offset: _description.text.length);
  }

  Future<void> _openAiProposal({required bool autoStartFromText}) async {
    final goal = ref.read(onboardingControllerProvider).goals.where((g) => g.title == _goalTitle).firstOrNull;
    final applied = await showRoadmapProposalSheet(
      context,
      goalId: goal?.id,
      goalTitle: _goalTitle ?? goal?.title,
      initialText: _description.text,
      autoStartFromText: autoStartFromText,
    );
    if (!mounted || applied == null) return;
    final text = (applied.description.isNotEmpty ? applied.description : applied.title).trim();
    final bounded = text.length > RoadmapDraft.maxDescriptionLength
        ? text.substring(0, RoadmapDraft.maxDescriptionLength)
        : text;
    _description.text = bounded;
    _description.selection = TextSelection.collapsed(offset: bounded.length);
    _aiRoadmapId = applied.roadmapId;
    ref.read(onboardingControllerProvider.notifier).setRoadmap(
          description: bounded,
          goalTitle: _goalTitle,
          id: applied.roadmapId,
        );
    ref.invalidate(goalsProvider);
  }

  Future<void> _buildManually() async {
    final steps = await showRoadmapBuilderSheet(context, goalTitle: _goalTitle);
    if (!mounted || steps == null) return;
    final description = describeSteps(steps, RoadmapDraft.maxDescriptionLength);
    final goal = ref.read(onboardingControllerProvider).goals.where((g) => g.title == _goalTitle).firstOrNull;
    String? id;
    if (goal?.id != null) {
      setState(() => _saving = true);
      final saved = await runGuarded(context, () async {
        id = await ref
            .read(goalsProvider.notifier)
            .saveOnboardingRoadmap(
              goalId: goal!.id!,
              title: goal.title,
              description: description,
              replacing: _aiRoadmapId ?? ref.read(onboardingControllerProvider).roadmap?.id,
              steps: steps,
            );
      });
      if (!mounted) return;
      setState(() => _saving = false);
      if (!saved) return;
    }
    _description.text = description;
    ref.read(onboardingControllerProvider.notifier).setRoadmap(description: description, goalTitle: _goalTitle, id: id);
    OnboardingScaffold.advance(context, AppRoutes.onboardingResources);
  }

  Future<void> _addRoadmap() async {
    final description = _description.text.trim();
    final goal = ref.read(onboardingControllerProvider).goals.where((g) => g.title == _goalTitle).firstOrNull;
    final bounded = description.length > RoadmapDraft.maxDescriptionLength
        ? description.substring(0, RoadmapDraft.maxDescriptionLength)
        : description;
    var id = _aiRoadmapId;
    if (goal?.id != null) {
      setState(() => _saving = true);
      final saved = await runGuarded(context, () async {
        if (id != null) {
          await ref.read(goalsRepositoryProvider).updateRoadmap(roadmapId: id!, description: bounded);
          ref.invalidate(goalsProvider);
        } else {
          id = await ref
              .read(goalsProvider.notifier)
              .saveOnboardingRoadmap(
                goalId: goal!.id!,
                title: goal.title,
                description: bounded,
                replacing: ref.read(onboardingControllerProvider).roadmap?.id,
              );
        }
      });
      if (!mounted) return;
      setState(() => _saving = false);
      if (!saved) return;
    }
    ref.read(onboardingControllerProvider.notifier).setRoadmap(description: description, goalTitle: _goalTitle, id: id);
    OnboardingScaffold.advance(context, AppRoutes.onboardingResources);
  }

  @override
  Widget build(BuildContext context) {
    final goals = ref.watch(onboardingControllerProvider.select((d) => d.goals));

    return OnboardingScaffold(
      step: 4,
      title: 'How do you want to get there?',
      intro:
          'Add a roadmap you already follow, or describe the path in your own words. '
          'Kairon will organize it around your schedule.',
      content: [
        if (goals.isNotEmpty) ...[
          Row(
            children: [
              Text('FOR GOAL', style: AppTypography.labelMd.copyWith(color: AppColors.textSecondary, letterSpacing: 1)),
              const SizedBox(width: AppSpacing.md),
              Flexible(
                child: _GoalSelector(
                  goals: goals,
                  selected: _goalTitle,
                  onSelected: (title) => setState(() => _goalTitle = title),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
        ],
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
              Row(
                children: [
                  Expanded(child: Text('Describe in your own words', style: AppTypography.labelLg)),
                  ValueListenableBuilder(
                    valueListenable: _description,
                    builder: (_, value, _) => Text(
                      '${value.text.length} / ${RoadmapDraft.maxDescriptionLength}',
                      style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: _description,
                minLines: 4,
                maxLines: 6,
                maxLength: RoadmapDraft.maxDescriptionLength,
                buildCounter: (_, {required currentLength, required isFocused, required maxLength}) => null,
                textCapitalization: TextCapitalization.sentences,
                style: AppTypography.bodyLg,
                decoration: const InputDecoration(
                  hintText:
                      'Tell Kairon how you want to reach your goal… e.g., Start with foundational concepts, '
                      'then practical exercises, followed by a capstone project.',
                  hintMaxLines: 4,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Row(
                children: [
                  FilledButton.tonalIcon(
                    onPressed: _saving ? null : _openVoiceDraft,
                    icon: const Icon(Symbols.mic, size: 20),
                    label: const Text('Voice draft'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 40),
                      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                      shape: const RoundedRectangleBorder(borderRadius: AppRadii.sm),
                      textStyle: AppTypography.labelLg,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Flexible(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: InkWell(
                        borderRadius: AppRadii.sm,
                        onTap: _saving ? null : () => _openAiProposal(autoStartFromText: true),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs, vertical: AppSpacing.xs),
                          child: Text(
                            'AI arranges into stages',
                            textAlign: TextAlign.end,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.bodySm.copyWith(color: AppColors.accent, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const OrDivider(padding: EdgeInsets.symmetric(vertical: 20)),
        ImportCard(
          title: 'Import existing roadmap',
          subtitle: 'PDF, curriculum link, or syllabus image',
          onTap: _saving ? () {} : () => _openAiProposal(autoStartFromText: false),
        ),
        const SizedBox(height: AppSpacing.md),
        Center(
          child: TextButton.icon(
            onPressed: _saving ? null : _buildManually,
            icon: const Icon(Symbols.add_circle, size: 20),
            label: const Text('Create manually step by step'),
            style: TextButton.styleFrom(foregroundColor: AppColors.accent),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        const OnboardingNote(
          text:
              'Roadmaps define milestones and sequence. Kairon translates them into actionable weekly study blocks '
              'and daily tasks.',
        ),
      ],
      footer: [
        ValueListenableBuilder(
          valueListenable: _description,
          builder: (_, value, _) => OnboardingContinueButton(
            label: 'Add roadmap',
            onPressed: value.text.trim().isEmpty || _saving ? null : _addRoadmap,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        TextButton(
          onPressed: () => OnboardingScaffold.advance(context, AppRoutes.onboardingResources),
          child: const Text('Skip for now'),
        ),
        Text(
          'You can attach or build roadmaps at any time.',
          textAlign: TextAlign.center,
          style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary),
        ),
      ],
    );
  }
}

class _GoalSelector extends StatelessWidget {
  const _GoalSelector({required this.goals, required this.selected, required this.onSelected});

  final List<GoalDraft> goals;
  final String? selected;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    return MenuAnchor(
      menuChildren: [
        for (final g in goals)
          MenuItemButton(
            onPressed: () => onSelected(g.title),
            trailingIcon: g.title == selected ? const Icon(Symbols.check, size: 18, color: AppColors.accent) : null,
            child: Text(g.title, style: AppTypography.bodyMd),
          ),
      ],
      builder: (context, menu, _) => Material(
        color: AppColors.surface,
        borderRadius: AppRadii.full,
        elevation: 1,
        shadowColor: AppColors.shadow.withValues(alpha: 0.3),
        child: InkWell(
          borderRadius: AppRadii.full,
          onTap: () => menu.isOpen ? menu.close() : menu.open(),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Symbols.center_focus_strong, size: 18, color: AppColors.accent),
                const SizedBox(width: AppSpacing.sm),
                Flexible(
                  child: Text(
                    selected ?? goals.first.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.labelLg.copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                const Icon(Symbols.expand_more, size: 18),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
