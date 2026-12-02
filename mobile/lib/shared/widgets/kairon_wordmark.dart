import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';

/// "Kairon" + accent dot, optionally with the "PERSONAL PLANNING SYSTEM" descriptor (DESIGN.md §8.2).
class KaironWordmark extends StatelessWidget {
  const KaironWordmark({
    super.key,
    this.fontSize = 18,
    this.fontWeight = FontWeight.w600,
    this.showDescriptor = true,
    this.descriptorStyle,
    this.descriptorGap = 4,
  });

  final double fontSize;
  final FontWeight fontWeight;
  final bool showDescriptor;
  final TextStyle? descriptorStyle;
  final double descriptorGap;

  @override
  Widget build(BuildContext context) {
    final dot = fontSize * 0.26;
    final name = Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(
          'Kairon',
          style: AppTypography.headlineSm.copyWith(
            fontSize: fontSize,
            height: 1.1,
            fontWeight: fontWeight,
            letterSpacing: -0.02 * fontSize,
          ),
        ),
        Container(
          width: dot,
          height: dot,
          margin: EdgeInsets.only(left: dot * 0.5, bottom: fontSize * 0.2),
          decoration: const BoxDecoration(color: AppColors.accent, shape: BoxShape.circle),
        ),
      ],
    );

    return Semantics(
      label: 'Kairon',
      excludeSemantics: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          name,
          if (showDescriptor) ...[
            SizedBox(height: descriptorGap),
            Text('PERSONAL PLANNING SYSTEM', style: descriptorStyle ?? AppTypography.eyebrow),
          ],
        ],
      ),
    );
  }
}
