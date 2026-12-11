import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../shared/widgets/kairon_sheet.dart';

/// "Paste a key, then connect": the no-OAuth way into an integration. Secrets stay obscured; links don't.
class KeyConnectForm extends StatelessWidget {
  const KeyConnectForm({
    super.key,
    required this.label,
    required this.hint,
    required this.helper,
    required this.buttonLabel,
    required this.busy,
    required this.onConnect,
    this.secret = true,
    this.primary = false,
  });

  final String label;
  final String hint;
  final String helper;
  final String buttonLabel;
  final bool busy;
  final bool secret;

  /// Filled (the sheet's one primary action) or outlined (when another primary action sits above it).
  final bool primary;
  final void Function(String value) onConnect;

  @override
  Widget build(BuildContext context) => SheetTextControllerScope(
    builder: (context, controller) => ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        final text = value.text.trim();
        final submit = busy || text.length < 8 ? null : () => onConnect(text);
        final button = primary
            ? FilledButton(onPressed: submit, child: Text(buttonLabel))
            : OutlinedButton(onPressed: submit, child: Text(buttonLabel));
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FieldLabel(label),
            TextField(
              controller: controller,
              obscureText: secret,
              autocorrect: false,
              enableSuggestions: false,
              keyboardType: secret ? TextInputType.visiblePassword : TextInputType.url,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => submit?.call(),
              decoration: InputDecoration(hintText: hint),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(helper, style: AppTypography.bodySm.copyWith(color: AppColors.textTertiary)),
            const SizedBox(height: AppSpacing.md),
            button,
          ],
        );
      },
    ),
  );
}
