import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/routing/app_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_elevation.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../shared/widgets/async_states.dart';
import '../../../goals/data/goals_repository.dart';
import '../../../goals/domain/goal_models.dart';
import '../../domain/onboarding_models.dart';
import '../controllers/onboarding_controller.dart';
import '../widgets/onboarding_scaffold.dart';

/// S06 — step 3: desired outcomes.
class GoalsScreen extends ConsumerStatefulWidget {
  const GoalsScreen({super.key});

  @override
  ConsumerState<GoalsScreen> createState() => _GoalsScreenState();
}

class _GoalsScreenState extends ConsumerState<GoalsScreen> {
  final _title = TextEditingController();
  final _titleFocus = FocusNode();
  LifeDomain? _category;
  DateTime? _targetDate;
  GoalPriority _priority = GoalPriority.normal;
  int? _weekly;

  @override
  void dispose() {
    _title.dispose();
    _titleFocus.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateUtils.dateOnly(DateTime.now());
    final picked = await showDatePicker(
      context: context,
      initialDate: _targetDate ?? now.add(const Duration(days: 30)),
      firstDate: now,
      lastDate: now.add(const Duration(days: 365 * 5)),
      helpText: 'Target date',
    );
    if (picked != null) setState(() => _targetDate = picked);
  }

  bool _saving = false;

  /// Saves the goal on the server first, so the draft always carries a real id.
  Future<void> _addGoal() async {
    final title = _title.text.trim();
    if (title.isEmpty || _saving) {
      _titleFocus.requestFocus();
      return;
    }
    setState(() => _saving = true);
    String? id;
    final saved = await runGuarded(context, () async {
      id = await ref
          .read(goalsProvider.notifier)
          .addGoal(
            title: title,
            priority: _priority,
            category: _category,
            targetDate: _targetDate,
            weeklyTargetMinutes: _weekly,
          );
    });
    if (!mounted) return;
    setState(() => _saving = false);
    if (!saved) return;
    ref
        .read(onboardingControllerProvider.notifier)
        .addGoal(
          GoalDraft(
            title: title,
            category: _category,
            targetDate: _targetDate,
            priority: _priority,
            id: id,
            weeklyTargetMinutes: _weekly,
          ),
        );
    _title.clear();
    setState(() {
      _category = null;
      _targetDate = null;
      _priority = GoalPriority.normal;
      _weekly = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final goals = ref.watch(onboardingControllerProvider.select((d) => d.goals));

    return OnboardingScaffold(
      step: 4,
      title: 'What are you working toward?',
      intro: 'Add the things you want to make progress on. Kairon will help you turn them into a realistic plan.',
      content: [
        Container(
          padding: const EdgeInsets.all(AppSpacing.lg),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: AppRadii.md,
            boxShadow: AppElevation.level2,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Goal title', style: AppTypography.labelLg),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                controller: _title,
                focusNode: _titleFocus,
                maxLength: GoalDraft.maxTitleLength,
                buildCounter: (_, {required currentLength, required isFocused, required maxLength}) => null,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _addGoal(),
                style: AppTypography.bodyLg,
                decoration: const InputDecoration(hintText: 'e.g., Complete Python roadmap, Prepare for exams...'),
              ),
              const SizedBox(height: AppSpacing.lg),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  _MenuPill<LifeDomain>(
                    icon: Symbols.label,
                    label: _category?.shortLabel ?? 'Category',
                    highlighted: _category != null,
                    options: {for (final d in LifeDomain.values) d: d.shortLabel},
                    onSelected: (d) => setState(() => _category = d),
                  ),
                  _Pill(
                    icon: Symbols.calendar_today,
                    label: _targetDate == null ? 'Target date' : DateFormat.yMMMd().format(_targetDate!),
                    filled: _targetDate != null,
                    onTap: _pickDate,
                  ),
                  _MenuPill<GoalPriority>(
                    icon: Symbols.flag,
                    iconColor: AppColors.accent,
                    label: _priority.label,
                    options: {for (final p in GoalPriority.values) p: p.label},
                    onSelected: (p) => setState(() => _priority = p),
                  ),
                  _MenuPill<int>(
                    icon: Symbols.timelapse,
                    label: _weekly == null ? 'Hours / week' : weeklyTargetLabel(_weekly),
                    highlighted: _weekly != null,
                    options: {0: 'No weekly target', for (final m in weeklyTargetOptions.nonNulls) m: weeklyTargetLabel(m)},
                    onSelected: (m) => setState(() => _weekly = m == 0 ? null : m),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              FilledButton.tonalIcon(
                onPressed: _saving ? null : _addGoal,
                icon: const Icon(Symbols.add, size: 20),
                label: const Text('Add goal'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(44),
                  shape: const RoundedRectangleBorder(borderRadius: AppRadii.sm),
                ),
              ),
              for (final (i, goal) in goals.indexed) ...[
                const SizedBox(height: AppSpacing.sm),
                _GoalRow(
                  goal: goal,
                  onRemove: () async {
                    final removed =
                        goal.id == null ||
                        await runGuarded(context, () => ref.read(goalsProvider.notifier).deleteGoal(goal.id!));
                    if (removed) ref.read(onboardingControllerProvider.notifier).removeGoalAt(i);
                  },
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        const OnboardingNote(
          text:
              'Goals define your desired outcomes. Kairon will later break them into roadmaps, '
              'milestones, and focused schedule blocks.',
        ),
      ],
      footer: [
        OnboardingContinueButton(onPressed: () => OnboardingScaffold.advance(context, AppRoutes.onboardingRoadmap)),
        const SizedBox(height: AppSpacing.xs),
        TextButton(
          onPressed: () => OnboardingScaffold.advance(context, AppRoutes.onboardingRoadmap),
          child: const Text('Skip for now'),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'You can refine priorities and add goals at any time in your workspace.',
          textAlign: TextAlign.center,
          style: AppTypography.labelSm.copyWith(color: AppColors.textTertiary, height: 1.5),
        ),
      ],
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.icon,
    required this.label,
    required this.onTap,
    this.filled = false,
    this.iconColor,
    this.trailing,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool filled;
  final Color? iconColor;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final fg = filled ? AppColors.onAccent : AppColors.textSecondary;
    return Material(
      color: filled ? AppColors.accent : AppColors.surfaceElevated,
      borderRadius: AppRadii.sm,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadii.sm,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 36),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 18, color: filled ? fg : (iconColor ?? fg)),
                const SizedBox(width: 6),
                Text(label, style: AppTypography.labelLg.copyWith(color: filled ? fg : AppColors.textPrimary)),
                if (trailing != null) ...[const SizedBox(width: 4), trailing!],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MenuPill<T> extends StatelessWidget {
  const _MenuPill({
    required this.icon,
    required this.label,
    required this.options,
    required this.onSelected,
    this.iconColor,
    this.highlighted = false,
  });

  final IconData icon;
  final String label;
  final Map<T, String> options;
  final ValueChanged<T> onSelected;
  final Color? iconColor;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    return MenuAnchor(
      menuChildren: [
        for (final MapEntry(:key, :value) in options.entries)
          MenuItemButton(
            onPressed: () => onSelected(key),
            child: Text(value, style: AppTypography.bodyMd),
          ),
      ],
      builder: (context, menu, _) => _Pill(
        icon: icon,
        label: label,
        iconColor: iconColor ?? (highlighted ? AppColors.textPrimary : null),
        onTap: () => menu.isOpen ? menu.close() : menu.open(),
        trailing: const Icon(Symbols.expand_more, size: 16, color: AppColors.textSecondary),
      ),
    );
  }
}

class _GoalRow extends StatelessWidget {
  const _GoalRow({required this.goal, required this.onRemove});

  final GoalDraft goal;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final meta = [
      ?goal.category?.shortLabel,
      if (goal.targetDate != null) DateFormat.MMMd().format(goal.targetDate!),
      if (goal.priority == GoalPriority.high) 'High',
      if (goal.weeklyTargetMinutes != null) weeklyTargetLabel(goal.weeklyTargetMinutes),
    ];

    return Container(
      padding: const EdgeInsets.only(left: AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.canvas,
        borderRadius: AppRadii.md,
        border: Border.all(color: AppColors.dividerSubtle),
      ),
      child: Row(
        children: [
          const Icon(Symbols.flag, size: 20, color: AppColors.accent),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(goal.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTypography.bodyMd),
                  if (meta.isNotEmpty)
                    Text(meta.join(' · '), style: AppTypography.labelSm.copyWith(color: AppColors.textTertiary)),
                ],
              ),
            ),
          ),
          IconButton(
            onPressed: onRemove,
            tooltip: 'Remove goal',
            icon: const Icon(Symbols.close, size: 18, color: AppColors.textTertiary),
          ),
        ],
      ),
    );
  }
}
