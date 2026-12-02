import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_typography.dart';

/// Seven equal day cells (DESIGN.md §9.8). The selected day is accent-filled.
class DayStrip extends StatelessWidget {
  const DayStrip({super.key, required this.days, required this.selected, required this.onSelected});

  final List<DateTime> days;
  final int selected;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (final (i, d) in days.indexed) ...[
          if (i > 0) const SizedBox(width: 6),
          Expanded(
            child: _Cell(day: d, selected: i == selected, onTap: () => onSelected(i)),
          ),
        ],
      ],
    );
  }
}

class _Cell extends StatelessWidget {
  const _Cell({required this.day, required this.selected, required this.onTap});
  final DateTime day;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? AppColors.onAccent : AppColors.textPrimary;
    return Semantics(
      selected: selected,
      button: true,
      label: DateFormat.MMMMEEEEd().format(day),
      excludeSemantics: true,
      child: Material(
        color: selected ? AppColors.accent : AppColors.surface,
        borderRadius: AppRadii.md,
        shadowColor: AppColors.shadow,
        elevation: selected ? 0 : 0.5,
        child: InkWell(
          onTap: onTap,
          borderRadius: AppRadii.md,
          child: SizedBox(
            height: 54,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  DateFormat.E().format(day).toUpperCase(),
                  style: AppTypography.labelSm.copyWith(color: selected ? fg : AppColors.textSecondary),
                ),
                const SizedBox(height: 2),
                Text('${day.day}', style: AppTypography.headlineSm.copyWith(color: fg, fontSize: 18)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
