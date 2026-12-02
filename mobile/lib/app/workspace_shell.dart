import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_elevation.dart';
import '../core/theme/app_radii.dart';
import '../core/theme/app_spacing.dart';
import '../core/theme/app_typography.dart';
import '../shared/widgets/kairon_wordmark.dart';
import '../shared/widgets/not_yet_available.dart';

enum WorkspaceTab {
  today('Today', Symbols.home),
  plan('Plan', Symbols.calendar_month),
  goals('Goals', Symbols.adjust),
  resources('Resources', Symbols.menu_book),
  settings('Settings', Symbols.settings);

  const WorkspaceTab(this.label, this.icon);
  final String label;
  final IconData icon;
}

/// Workspace shell (DESIGN.md §9.3): persistent 5-tab bottom bar backed by StatefulShellRoute.
class WorkspaceShell extends StatelessWidget {
  const WorkspaceShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context) {
    final tab = WorkspaceTab.values[navigationShell.currentIndex];
    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: _BottomBar(
        selected: tab,
        onSelected: (t) => navigationShell.goBranch(t.index, initialLocation: t.index == navigationShell.currentIndex),
      ),
    );
  }
}

/// Root top bar for Today, Plan, Goals, Resources, Settings (DESIGN.md §9.2.1).
class WorkspaceRootAppBar extends StatelessWidget implements PreferredSizeWidget {
  const WorkspaceRootAppBar({super.key, required this.tab});

  final WorkspaceTab tab;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      backgroundColor: AppColors.canvas,
      surfaceTintColor: Colors.transparent,
      automaticallyImplyLeading: false,
      titleSpacing: AppSpacing.gutter,
      title: Row(
        children: [
          const KaironWordmark(fontSize: 20, showDescriptor: false),
          const SizedBox(width: AppSpacing.md),
          Container(width: 1, height: 16, color: AppColors.textSecondary.withValues(alpha: 0.5)),
          const SizedBox(width: AppSpacing.md),
          Text(tab.label, style: AppTypography.bodyLg.copyWith(color: AppColors.textSecondary)),
        ],
      ),
      actions: const [_NotificationAction(), _ProfileAvatarAction()],
    );
  }
}

/// Detail top bar for S15, S16, S17 (DESIGN.md §9.2.2).
class WorkspaceDetailAppBar extends StatelessWidget implements PreferredSizeWidget {
  const WorkspaceDetailAppBar({super.key, required this.breadcrumb, this.menuItems});

  final String breadcrumb;
  final List<PopupMenuEntry<VoidCallback>>? menuItems;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      backgroundColor: AppColors.canvas,
      surfaceTintColor: Colors.transparent,
      titleSpacing: 0,
      leading: IconButton(
        onPressed: () => context.pop(),
        tooltip: 'Back',
        icon: const Icon(Symbols.arrow_back, size: 22),
      ),
      title: Text(
        breadcrumb,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppTypography.labelLg.copyWith(fontSize: 16, fontWeight: FontWeight.w600),
      ),
      actions: [
        if (menuItems != null && menuItems!.isNotEmpty)
          PopupMenuButton<VoidCallback>(
            tooltip: 'More options',
            icon: const Icon(Symbols.more_horiz, size: 22),
            color: AppColors.surface,
            shape: const RoundedRectangleBorder(borderRadius: AppRadii.md),
            onSelected: (fn) => fn(),
            itemBuilder: (_) => menuItems!,
          ),
        const _ProfileAvatarAction(),
      ],
    );
  }
}

class _NotificationAction extends StatelessWidget {
  const _NotificationAction();

  @override
  Widget build(BuildContext context) {
    return IconButton(
      // shortcut: Notifications screen is Wave 2 (DESIGN.md §15).
      onPressed: () => showNotYetAvailable(context, 'Notifications'),
      tooltip: 'Notifications',
      icon: const Icon(Symbols.notifications),
    );
  }
}

class _ProfileAvatarAction extends StatelessWidget {
  const _ProfileAvatarAction();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: AppSpacing.md, left: AppSpacing.xs),
      child: Semantics(
        button: true,
        label: 'Profile',
        child: InkResponse(
          // shortcut: Profile/Settings screen is Wave 2 (DESIGN.md §15).
          onTap: () => showNotYetAvailable(context, 'Profile'),
          child: const CircleAvatar(
            radius: 18,
            backgroundColor: AppColors.accent,
            child: Icon(Symbols.person, size: 20, color: AppColors.onAccent),
          ),
        ),
      ),
    );
  }
}

/// Calm Wave 2 placeholder tab for Resources and Settings until designed.
class Wave2TabPlaceholder extends StatelessWidget {
  const Wave2TabPlaceholder({super.key, required this.tab, required this.description});

  final WorkspaceTab tab;
  final String description;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: WorkspaceRootAppBar(tab: tab),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: const BoxDecoration(color: AppColors.surfaceElevated, borderRadius: AppRadii.md),
                child: Icon(tab.icon, size: 24, color: AppColors.textSecondary),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(tab.label, style: AppTypography.headlineMd),
              const SizedBox(height: AppSpacing.sm),
              Text(
                description,
                textAlign: TextAlign.center,
                style: AppTypography.bodyMd.copyWith(color: AppColors.textSecondary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.selected, required this.onSelected});
  final WorkspaceTab selected;
  final ValueChanged<WorkspaceTab> onSelected;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.surface.withValues(alpha: 0.95),
        border: const Border(top: BorderSide(color: AppColors.dividerSubtle)),
        boxShadow: AppElevation.level3,
      ),
      child: SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 64),
          child: Row(
            children: [
              for (final t in WorkspaceTab.values)
                Expanded(
                  child: Semantics(
                    selected: t == selected,
                    button: true,
                    label: t.label,
                    excludeSemantics: true,
                    child: InkWell(
                      onTap: () => onSelected(t),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              t.icon,
                              size: 24,
                              fill: t == selected ? 1 : 0,
                              color: t == selected ? AppColors.textPrimary : AppColors.textSecondary,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              t.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.labelMd.copyWith(
                                color: t == selected ? AppColors.textPrimary : AppColors.textSecondary,
                                fontWeight: t == selected ? FontWeight.w600 : FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Container(
                              width: 4,
                              height: 4,
                              decoration: BoxDecoration(
                                color: t == selected ? AppColors.accent : Colors.transparent,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
