import 'package:flutter/material.dart';

import '../../../core/networking/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../shared/widgets/kairon_sheet.dart';
import '../../onboarding/domain/onboarding_models.dart';

/// Wave 2 — add a resource link (S15/S16 "Add link"). [onSave] gets the trimmed link, optional name and type.
Future<void> showLinkSheet(
  BuildContext context, {
  required Future<void> Function(String url, String? title, ResourceType type) onSave,
}) => showKaironSheet<void>(
  context,
  title: 'Add a link',
  intro: 'A course, doc or video you learn from. It opens in your browser.',
  builder: (_) => _LinkForm(onSave: onSave),
);

class _LinkForm extends StatefulWidget {
  const _LinkForm({required this.onSave});
  final Future<void> Function(String url, String? title, ResourceType type) onSave;

  @override
  State<_LinkForm> createState() => _LinkFormState();
}

class _LinkFormState extends State<_LinkForm> {
  final _url = TextEditingController();
  final _title = TextEditingController();
  ResourceType _type = ResourceType.website;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _url.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _url.dispose();
    _title.dispose();
    super.dispose();
  }

  /// Same rule the server enforces: a full http(s) address. Anything else never becomes a link.
  String? get _linkProblem {
    final text = _url.text.trim();
    if (text.isEmpty) return null;
    final uri = Uri.tryParse(text.contains('://') ? text : 'https://$text');
    final ok = uri != null && (uri.scheme == 'https' || uri.scheme == 'http') && uri.host.contains('.');
    return ok ? null : 'Enter a web address that starts with http:// or https://.';
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final text = _url.text.trim();
    final title = _title.text.trim();
    try {
      await widget.onSave(text.contains('://') ? text : 'https://$text', title.isEmpty ? null : title, _type);
      if (mounted) Navigator.pop(context);
    } on ApiException catch (e) {
      setState(() {
        _busy = false;
        _error = e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final problem = _linkProblem;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const FieldLabel('Link'),
        TextField(
          controller: _url,
          autofocus: true,
          maxLength: 2048,
          keyboardType: TextInputType.url,
          autocorrect: false,
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(hintText: 'https://docs.python.org', counterText: '', errorText: problem),
        ),
        const SizedBox(height: AppSpacing.lg),
        const FieldLabel('Name (optional)'),
        TextField(
          controller: _title,
          maxLength: 200,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(hintText: 'Defaults to the site name', counterText: ''),
        ),
        const SizedBox(height: AppSpacing.lg),
        const FieldLabel('Type'),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            for (final t in ResourceType.values)
              SheetChoiceChip(label: t.label, selected: _type == t, onTap: () => setState(() => _type = t)),
          ],
        ),
        if (_error != null) ...[const SizedBox(height: AppSpacing.lg), FormErrorText(_error!)],
        const SizedBox(height: AppSpacing.xl),
        SheetSubmitButton(
          label: 'Add link',
          busy: _busy,
          onPressed: _url.text.trim().isEmpty || problem != null ? null : _save,
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          'Only http and https links open from Kairon.',
          textAlign: TextAlign.center,
          style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary),
        ),
      ],
    );
  }
}
