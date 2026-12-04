import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../app/workspace_shell.dart';
import '../../../../core/routing/app_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../shared/widgets/open_link.dart';
import '../../../../shared/widgets/resource_item_tile.dart';
import '../../../goals/data/goals_repository.dart';
import '../../../goals/domain/goal_models.dart';

/// Resources tab (DESIGN.md §15): every resource, grouped by the goal it supports.
class ResourceLibraryScreen extends ConsumerStatefulWidget {
  const ResourceLibraryScreen({super.key});

  @override
  ConsumerState<ResourceLibraryScreen> createState() => _ResourceLibraryScreenState();
}

class _ResourceLibraryScreenState extends ConsumerState<ResourceLibraryScreen> {
  String? _goalFilter; // null = all goals

  @override
  Widget build(BuildContext context) {
    final goals = (ref.watch(goalsProvider).value ?? const <GoalItem>[]).where((g) => g.resources.isNotEmpty).toList();
    final shown = _goalFilter == null ? goals : goals.where((g) => g.id == _goalFilter).toList();
    final total = goals.fold(0, (n, g) => n + g.resources.length);

    return Scaffold(
      appBar: const WorkspaceRootAppBar(tab: WorkspaceTab.resources),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, AppSpacing.sm, AppSpacing.gutter, AppSpacing.xxl),
        children: [
          Text('Resources', style: AppTypography.headlineLg),
          const SizedBox(height: AppSpacing.xs),
          Text(
            total == 0
                ? 'What you learn from, by goal.'
                : '$total ${total == 1 ? 'resource' : 'resources'} across your goals',
            style: AppTypography.bodyLg.copyWith(color: AppColors.textSecondary),
          ),
          if (goals.isEmpty)
            const _EmptyState()
          else ...[
            const SizedBox(height: AppSpacing.lg),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _FilterChip(
                    label: 'All',
                    selected: _goalFilter == null,
                    onTap: () => setState(() => _goalFilter = null),
                  ),
                  for (final g in goals)
                    _FilterChip(
                      label: g.shortTitle,
                      selected: _goalFilter == g.id,
                      onTap: () => setState(() => _goalFilter = g.id),
                    ),
                ],
              ),
            ),
            for (final goal in shown) ...[
              const SizedBox(height: AppSpacing.xl),
              Text(goal.title, style: AppTypography.headlineSm),
              const SizedBox(height: AppSpacing.md),
              for (final r in goal.resources)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: ResourceItemTile(
                    icon: r.icon,
                    title: r.title,
                    meta: r.meta,
                    trailingIcon: r.url == null ? Symbols.chevron_right : Symbols.open_in_new,
                    onTap: () =>
                        r.url == null ? context.go(AppRoutes.goalDetailPath(goal.id)) : openLink(context, r.url),
                  ),
                ),
            ],
          ],
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: AppSpacing.sm),
      child: Semantics(
        selected: selected,
        button: true,
        child: Material(
          color: selected ? AppColors.accentSubtle : AppColors.surfaceElevated,
          borderRadius: AppRadii.full,
          child: InkWell(
            onTap: onTap,
            borderRadius: AppRadii.full,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.sm),
              child: Text(
                label,
                style: AppTypography.labelLg.copyWith(color: selected ? AppColors.accent : AppColors.textPrimary),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xxxl),
      child: Column(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: const BoxDecoration(color: AppColors.surfaceElevated, borderRadius: AppRadii.md),
            child: const Icon(Symbols.menu_book, size: 24, color: AppColors.textSecondary),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text('No resources yet', style: AppTypography.headlineSm),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Courses, docs and videos you add to a goal show up here.',
            textAlign: TextAlign.center,
            style: AppTypography.bodyMd.copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: AppSpacing.lg),
          OutlinedButton(onPressed: () => context.go(AppRoutes.goals), child: const Text('Go to goals')),
        ],
      ),
    );
  }
}
