import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_elevation.dart';
import '../core/theme/app_radii.dart';
import '../core/theme/app_spacing.dart';
import '../core/theme/app_typography.dart';
import '../core/routing/app_router.dart';
import '../features/notifications/presentation/notifications_sheet.dart';
import '../features/auth/data/auth_repository.dart';
import '../features/plan/data/plan_repository.dart';
import '../features/profile/presentation/profile_avatar.dart';
import '../shared/widgets/kairon_wordmark.dart';
import '../shared/widgets/offline_sync_banner.dart';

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
/// On open and on return to the foreground it folds skipped sessions back into the plan (catch-up).
class WorkspaceShell extends ConsumerStatefulWidget {
  const WorkspaceShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  ConsumerState<WorkspaceShell> createState() => _WorkspaceShellState();
}

class _WorkspaceShellState extends ConsumerState<WorkspaceShell> {
  static const _catchUpEvery = Duration(minutes: 10);
  late final AppLifecycleListener _lifecycle = AppLifecycleListener(onResume: _catchUp);
  DateTime? _lastCatchUp;

  @override
  void initState() {
    super.initState();
    _lifecycle; // start listening
    WidgetsBinding.instance.addPostFrameCallback((_) => _catchUp());
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _catchUp() async {
    final now = DateTime.now();
    if (_lastCatchUp != null && now.difference(_lastCatchUp!) < _catchUpEvery) return;
    _lastCatchUp = now;
    final int missed;
    try {
      missed = await ref.read(planRepositoryProvider).catchUp();
    } catch (_) {
      return; // offline or server busy: the next open tries again; the plan stays readable
    }
    if (missed == 0 || !mounted) return;
    ref
      ..invalidate(todayPlanProvider)
      ..invalidate(weekPlanProvider)
      ..invalidate(scheduleChangesProvider);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          missed == 1
              ? 'A missed session was moved into the rest of your week.'
              : '$missed missed sessions were moved into the rest of your week.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final navigationShell = widget.navigationShell;
    final tab = WorkspaceTab.values[navigationShell.currentIndex];
    return Scaffold(
      body: Column(
        children: [
          Expanded(child: navigationShell),
          const OfflineSyncBanner(),
        ],
      ),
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
      actions: const [NotificationBell(), _ProfileAvatarAction()],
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

class _ProfileAvatarAction extends ConsumerWidget {
  const _ProfileAvatarAction();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.only(right: AppSpacing.md, left: AppSpacing.xs),
      child: Semantics(
        button: true,
        label: 'Profile',
        child: InkResponse(
          onTap: () => context.go(AppRoutes.settings),
          child: ProfileAvatar(user: ref.watch(authControllerProvider), radius: 18),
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
