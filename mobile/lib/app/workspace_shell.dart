import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_elevation.dart';
import '../core/theme/app_typography.dart';
import '../shared/widgets/kairon_wordmark.dart';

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

/// Workspace chrome (DESIGN.md §9.2.1 + §9.3): root top bar and the 5-tab bottom bar.
///
/// shortcut: only Today exists, so tabs are a plain bar; move to go_router's
/// StatefulShellRoute (one stack per tab) when Plan/Goals land.
class WorkspaceShell extends StatelessWidget {
  const WorkspaceShell({
    super.key,
    required this.tab,
    required this.body,
    required this.onTabSelected,
    required this.onNotifications,
    required this.onProfile,
  });

  final WorkspaceTab tab;
  final Widget body;
  final ValueChanged<WorkspaceTab> onTabSelected;
  final VoidCallback onNotifications;
  final VoidCallback onProfile;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.canvas,
        surfaceTintColor: Colors.transparent,
        automaticallyImplyLeading: false,
        titleSpacing: 16,
        title: Row(
          children: [
            const KaironWordmark(fontSize: 20, showDescriptor: false),
            const SizedBox(width: 12),
            Container(width: 1, height: 16, color: AppColors.textSecondary.withValues(alpha: 0.5)),
            const SizedBox(width: 12),
            Text(tab.label, style: AppTypography.bodyLg.copyWith(color: AppColors.textSecondary)),
          ],
        ),
        actions: [
          IconButton(onPressed: onNotifications, tooltip: 'Notifications', icon: const Icon(Symbols.notifications)),
          Padding(
            padding: const EdgeInsets.only(right: 12, left: 4),
            child: Semantics(
              button: true,
              label: 'Profile',
              child: InkResponse(
                onTap: onProfile,
                child: const CircleAvatar(
                  radius: 20,
                  backgroundColor: AppColors.accent,
                  child: Icon(Symbols.person, size: 22, color: AppColors.onAccent),
                ),
              ),
            ),
          ),
        ],
      ),
      body: body,
      bottomNavigationBar: _BottomBar(selected: tab, onSelected: onTabSelected),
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
        child: SizedBox(
          height: 64,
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
                      child: Column(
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
            ],
          ),
        ),
      ),
    );
  }
}
