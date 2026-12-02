import 'package:flutter/painting.dart';

import 'app_colors.dart';

/// DESIGN.md §7 — warm-tinted, low shadows. Level 1 is a border, not a shadow.
abstract final class AppElevation {
  static final level2 = [
    BoxShadow(color: AppColors.shadow.withValues(alpha: 0.05), offset: const Offset(0, 1), blurRadius: 8),
  ];
  static final level3 = [
    BoxShadow(color: AppColors.shadow.withValues(alpha: 0.04), offset: const Offset(0, -2), blurRadius: 12),
  ];
  static final level4 = [
    BoxShadow(color: AppColors.shadow.withValues(alpha: 0.10), offset: const Offset(0, 4), blurRadius: 16),
  ];
}
