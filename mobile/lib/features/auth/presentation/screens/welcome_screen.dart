import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/routing/app_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_elevation.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../shared/widgets/kairon_wordmark.dart';

/// S02 — one-statement product introduction.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, AppSpacing.xl, AppSpacing.gutter, AppSpacing.xxl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const _BrandHeader(),
              const SizedBox(height: 28),
              Text.rich(
                TextSpan(
                  text: 'Your time.\n',
                  children: [
                    TextSpan(
                      text: 'Planned intelligently.',
                      style: TextStyle(color: AppColors.accent),
                    ),
                  ],
                ),
                style: AppTypography.headlineLgMobile.copyWith(height: 1.3),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Kairon brings your schedule, goals, tasks and learning plans together — '
                'then helps you decide what to do and when.',
                style: AppTypography.bodyLg.copyWith(fontSize: 15, color: AppColors.textSecondary, height: 1.5),
              ),
              const SizedBox(height: 20),
              const _SchedulePreview(),
              const SizedBox(height: AppSpacing.xxl),
              FilledButton(onPressed: () => context.push(AppRoutes.auth), child: const Text('Get started')),
              const SizedBox(height: AppSpacing.xl),
              const _PageDots(count: 4, active: 0),
            ],
          ),
        ),
      ),
    );
  }
}

class _BrandHeader extends StatelessWidget {
  const _BrandHeader();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: AppColors.surfaceElevated,
                borderRadius: AppRadii.sm,
                boxShadow: AppElevation.level2,
              ),
              child: Stack(
                children: [
                  Center(
                    child: CustomPaint(size: const Size(12, 2), painter: _DashPainter()),
                  ),
                  Positioned(
                    right: 4,
                    top: 4,
                    child: Container(
                      width: 7,
                      height: 7,
                      decoration: const BoxDecoration(color: AppColors.accent, shape: BoxShape.circle),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            const KaironWordmark(fontSize: 20, fontWeight: FontWeight.w500, showDescriptor: false),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          'PERSONAL PLANNING SYSTEM',
          style: AppTypography.eyebrow.copyWith(letterSpacing: 11 * 0.1, color: AppColors.textTertiary),
        ),
      ],
    );
  }
}

/// Dashed connector from the Stitch header mark.
class _DashPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppColors.textSecondary
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round;
    final y = size.height / 2;
    for (double x = 0; x < size.width; x += 3.5) {
      canvas.drawLine(Offset(x, y), Offset(x + 1.5, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Static, illustrative "today" card: it shows what Kairon does without real data.
class _SchedulePreview extends StatelessWidget {
  const _SchedulePreview();

  static const _items = [
    _PreviewItem('09:00', 'Fixed', 'University Lecture', 'Hall B'),
    _PreviewItem('14:00', 'Focus block', 'Deep Work: Backend API', '60 min', isFocus: true),
    _PreviewItem('17:30', 'Habit', 'Gym & Recovery', '45 min'),
    _PreviewItem('19:30', 'Goal', 'Reading & System Design', '30 min'),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: AppColors.surface, borderRadius: AppRadii.md, boxShadow: AppElevation.level2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ColoredBox(
            color: AppColors.surfaceElevated.withValues(alpha: 0.4),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 14, AppSpacing.lg, AppSpacing.md),
              child: Row(
                children: [
                  Text('TODAY', style: AppTypography.labelSm.copyWith(color: AppColors.textTertiary)),
                  const _Dot(size: 4, color: AppColors.dividerMuted, margin: 8),
                  Expanded(
                    child: Text(
                      'Tue, Oct 24',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodySm.copyWith(fontSize: 13, fontWeight: FontWeight.w500),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 3),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: AppRadii.full,
                      boxShadow: AppElevation.level2,
                    ),
                    child: Text('4 commitments', style: AppTypography.labelSm.copyWith(color: AppColors.textSecondary)),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 20, AppSpacing.lg, AppSpacing.lg),
            child: Stack(
              children: [
                // Timeline rail behind the dots.
                Positioned(left: 3.5, top: 8, bottom: 12, child: Container(width: 1, color: AppColors.surfaceElevated)),
                Column(
                  children: [
                    for (final (i, item) in _items.indexed) ...[
                      if (i > 0) const SizedBox(height: 14),
                      _PreviewRow(item: item),
                    ],
                  ],
                ),
              ],
            ),
          ),
          ColoredBox(
            color: AppColors.surfaceElevated.withValues(alpha: 0.5),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
              child: Row(
                children: [
                  const Icon(Symbols.auto_awesome, size: 18, color: AppColors.accent),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      'Plan automatically adapted to your free slots',
                      style: AppTypography.bodySm.copyWith(fontSize: 13, color: AppColors.textSecondary),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PreviewItem {
  const _PreviewItem(this.time, this.tag, this.title, this.meta, {this.isFocus = false});
  final String time, tag, title, meta;
  final bool isFocus;
}

class _PreviewRow extends StatelessWidget {
  const _PreviewRow({required this.item});
  final _PreviewItem item;

  @override
  Widget build(BuildContext context) {
    final focus = item.isFocus;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 5),
          child: _Dot(size: 8, color: focus ? AppColors.accent : AppColors.dividerMuted, margin: 0),
        ),
        const SizedBox(width: AppSpacing.lg),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(item.time, style: AppTypography.labelLg.copyWith(fontSize: 13)),
                  const SizedBox(width: AppSpacing.sm),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                    decoration: BoxDecoration(
                      color: focus ? AppColors.accentSubtle : AppColors.surfaceElevated,
                      borderRadius: AppRadii.xs,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (focus) const _Dot(size: 6, color: AppColors.accent, margin: 0),
                        if (focus) const SizedBox(width: 4),
                        Text(
                          item.tag,
                          style: AppTypography.labelSm.copyWith(
                            color: focus ? AppColors.accent : AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                item.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.bodyMd.copyWith(
                  fontSize: 13,
                  color: focus ? AppColors.textPrimary : AppColors.textSecondary,
                  fontWeight: focus ? FontWeight.w500 : FontWeight.w400,
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Text(
            item.meta,
            style: AppTypography.labelSm.copyWith(color: focus ? AppColors.accent : AppColors.textTertiary),
          ),
        ),
      ],
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.size, required this.color, required this.margin});
  final double size;
  final Color color;
  final double margin;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    margin: EdgeInsets.symmetric(horizontal: margin),
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
  );
}

class _PageDots extends StatelessWidget {
  const _PageDots({required this.count, required this.active});
  final int count;
  final int active;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Page ${active + 1} of $count',
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < count; i++)
            Container(
              width: i == active ? 20 : 7,
              height: 7,
              margin: const EdgeInsets.symmetric(horizontal: 4),
              decoration: BoxDecoration(
                color: i == active ? AppColors.accent : AppColors.surfaceElevated,
                borderRadius: AppRadii.full,
              ),
            ),
        ],
      ),
    );
  }
}
