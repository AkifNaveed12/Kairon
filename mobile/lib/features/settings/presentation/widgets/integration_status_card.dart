import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../data/integrations_repository.dart';

/// Connection status block shared by the integration sheets (Google Calendar, GitHub, Notion).
class IntegrationStatusCard extends StatelessWidget {
  const IntegrationStatusCard({super.key, required this.item, required this.icon});
  final IntegrationStatusItem item;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final (bgColor, fgColor) = switch (item.status) {
      'connected' || 'syncing' => (AppColors.successSubtle, AppColors.textPrimary),
      'error' || 'reauthorization_required' => (AppColors.errorSubtle, AppColors.error),
      _ => (AppColors.surfaceElevated, AppColors.textSecondary),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
      decoration: BoxDecoration(color: bgColor, borderRadius: AppRadii.md),
      child: Row(
        children: [
          Icon(item.isConnected ? Symbols.check_circle : icon, size: 20, color: fgColor),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.statusLabel, style: AppTypography.labelLg.copyWith(color: fgColor)),
                if (item.externalAccountId != null)
                  Text(item.externalAccountId!, style: AppTypography.bodySm.copyWith(color: fgColor)),
                if (item.lastError != null && (item.hasError || item.needsReauth || item.isConnected))
                  Text(item.lastError!, style: AppTypography.bodySm.copyWith(color: AppColors.error)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Inline result line under an integration action (sync summary or a friendly error).
class IntegrationMessage extends StatelessWidget {
  const IntegrationMessage(this.message, {super.key, this.isError = false});
  final String message;
  final bool isError;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(AppSpacing.sm),
    decoration: BoxDecoration(
      color: isError ? AppColors.errorSubtle : AppColors.accentSubtle,
      borderRadius: AppRadii.sm,
    ),
    child: Text(
      message,
      style: AppTypography.bodySm.copyWith(color: isError ? AppColors.error : AppColors.textPrimary),
    ),
  );
}
