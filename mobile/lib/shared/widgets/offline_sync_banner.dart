import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/sync/sync_controller.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radii.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';

/// Compact persistent sync & offline status bar (`planning.md` §26, DESIGN.md tokens).
class OfflineSyncBanner extends ConsumerWidget {
  const OfflineSyncBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sync = ref.watch(syncControllerProvider);
    if (!sync.hasBanner) return const SizedBox.shrink();

    final isConflictOrFailure = sync.conflictMessage != null || sync.failedCount > 0;
    final bg = isConflictOrFailure ? AppColors.errorSubtle : AppColors.surfaceElevated;
    final iconColor = isConflictOrFailure ? AppColors.error : AppColors.accent;
    final icon = sync.conflictMessage != null
        ? Symbols.sync_problem
        : sync.isOffline
        ? Symbols.cloud_off
        : Symbols.sync;

    return Semantics(
      liveRegion: true,
      child: Material(
        color: bg,
        child: Container(
          decoration: const BoxDecoration(border: Border(top: BorderSide(color: AppColors.dividerSubtle))),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.gutter, vertical: AppSpacing.xs),
          child: Row(
            children: [
              Icon(icon, size: 18, color: iconColor),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      sync.bannerTitle(),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.labelMd.copyWith(
                        color: isConflictOrFailure ? AppColors.error : AppColors.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (sync.conflictMessage != null)
                      Text(
                        sync.conflictMessage!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary),
                      ),
                  ],
                ),
              ),
              if (sync.conflictMessage != null)
                TextButton(
                  onPressed: () => ref.read(syncControllerProvider.notifier).dismissConflict(),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.error,
                    minimumSize: const Size(44, 40),
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                    shape: const RoundedRectangleBorder(borderRadius: AppRadii.sm),
                  ),
                  child: const Text('Dismiss'),
                )
              else if (!sync.isSyncing)
                TextButton(
                  onPressed: () => ref.read(syncControllerProvider.notifier).flush(forceRetryFailed: true),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.accent,
                    minimumSize: const Size(44, 40),
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                    shape: const RoundedRectangleBorder(borderRadius: AppRadii.sm),
                  ),
                  child: const Text('Sync now'),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
