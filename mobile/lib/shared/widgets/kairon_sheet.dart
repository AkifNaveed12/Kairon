import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radii.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';

/// DESIGN.md §9.10 bottom sheet: `surface`, radius xl top, drag handle, title + optional intro, keyboard-safe.
Future<T?> showKaironSheet<T>(
  BuildContext context, {
  required String title,
  String? intro,
  required WidgetBuilder builder,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (sheetCtx) => SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        MediaQuery.viewInsetsOf(sheetCtx).bottom + AppSpacing.xl,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: const BoxDecoration(color: AppColors.dividerMuted, borderRadius: AppRadii.full),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(title, style: AppTypography.headlineSm),
          if (intro != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(intro, style: AppTypography.bodyMd.copyWith(color: AppColors.textSecondary)),
          ],
          const SizedBox(height: AppSpacing.lg),
          builder(sheetCtx),
        ],
      ),
    ),
  );
}

/// Label above a field (DESIGN.md §9.7).
class FieldLabel extends StatelessWidget {
  const FieldLabel(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
    child: Text(text, style: AppTypography.labelLg.copyWith(color: AppColors.textSecondary)),
  );
}

/// Inline form error: icon + text in `error`, never color alone (DESIGN.md §3.3, §12).
class FormErrorText extends StatelessWidget {
  const FormErrorText(this.message, {super.key});
  final String message;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(top: 1),
          child: Icon(Symbols.error, size: 18, color: AppColors.error),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Text(message, style: AppTypography.bodyMd.copyWith(color: AppColors.error)),
        ),
      ],
    ),
  );
}

/// Primary sheet action: spinner replaces the label while busy, width locked, no double submit (§9.1).
class SheetSubmitButton extends StatelessWidget {
  const SheetSubmitButton({super.key, required this.label, required this.busy, required this.onPressed});
  final String label;
  final bool busy;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => FilledButton(
    onPressed: busy ? null : onPressed,
    child: busy
        ? const SizedBox.square(
            dimension: 20,
            child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.onAccent),
          )
        : Text(label),
  );
}

/// Single-select pill in a sheet (S08 type-chip states).
class SheetChoiceChip extends StatelessWidget {
  const SheetChoiceChip({super.key, required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: selected,
    button: true,
    child: Material(
      color: selected ? AppColors.accent : AppColors.surfaceElevated,
      borderRadius: AppRadii.full,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadii.full,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44, minWidth: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            child: Center(
              widthFactor: 1,
              child: Text(
                label,
                style: AppTypography.labelLg.copyWith(color: selected ? AppColors.onAccent : AppColors.textPrimary),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Owns a local [TextEditingController] for a modal sheet and disposes it only after the route unmounts.
class SheetTextControllerScope extends StatefulWidget {
  const SheetTextControllerScope({super.key, this.initialText = '', required this.builder});

  final String initialText;
  final Widget Function(BuildContext context, TextEditingController controller) builder;

  @override
  State<SheetTextControllerScope> createState() => _SheetTextControllerScopeState();
}

class _SheetTextControllerScopeState extends State<SheetTextControllerScope> {
  late final TextEditingController _controller = TextEditingController(text: widget.initialText);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _controller);
}
