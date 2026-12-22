import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radii.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utilities/date_time_utils.dart';
import '../data/calendar_repository.dart';

/// "Mon, Wed · 08:00 – 10:00" or "Mon, Sep 21 · 08:00 – 10:00".
String describeCommitment(Commitment c) {
  final days = c.weekdays == null
      ? DateFormat.MMMEd().format(c.startAt)
      : c.weekdays!.length == 7
      ? 'Every day'
      : c.weekdays!.map((d) => DateFormat.E().format(DateTime(2024, 1, d))).join(', '); // 2024-01-01 = Monday
  return '$days · ${formatTimeRange(c.startAt, c.endAt)}';
}

/// Fixed commitment block (DESIGN.md §9.5): `surfaceElevated`, lock icon, never accent.
class CommitmentRow extends StatelessWidget {
  const CommitmentRow({super.key, required this.commitment, this.onRemove, this.onEdit});
  final Commitment commitment;
  final VoidCallback? onRemove;

  /// Opens the edit form (change time, days or name); the row is tappable only when set.
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final row = Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      padding: EdgeInsets.fromLTRB(AppSpacing.md, 10, onRemove == null ? AppSpacing.md : 0, 10),
      decoration: const BoxDecoration(color: AppColors.surfaceElevated, borderRadius: AppRadii.md),
      child: Row(
        children: [
          const Icon(Symbols.lock, size: 18, color: AppColors.textSecondary),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  commitment.title,
                  style: AppTypography.labelLg.copyWith(fontSize: 15, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 2),
                Text(
                  describeCommitment(commitment),
                  style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
          if (onRemove != null)
            IconButton(
              onPressed: onRemove,
              tooltip: 'Remove ${commitment.title}',
              icon: const Icon(Symbols.close, size: 20, color: AppColors.textSecondary),
            ),
        ],
      ),
    );
    if (onEdit == null) return row;
    return Semantics(
      button: true,
      hint: 'Edit',
      child: InkWell(onTap: onEdit, borderRadius: AppRadii.md, child: row),
    );
  }
}
