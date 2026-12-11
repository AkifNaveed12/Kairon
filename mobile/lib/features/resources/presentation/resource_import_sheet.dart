import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/networking/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radii.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../shared/widgets/or_divider.dart';
import '../../schedule/data/timetable_import_repository.dart';
import '../data/resource_import_repository.dart';

/// S08 "Import links or bookmarks": paste a reading list / bookmarks export, or pick a PDF or image.
/// Returns what was saved, or null when the user closes the sheet.
Future<ResourceImportResult?> showResourceImportSheet(BuildContext context, {String? goalId}) =>
    showModalBottomSheet<ResourceImportResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(sheetContext).bottom),
          child: SingleChildScrollView(child: _ResourceImportSheet(goalId: goalId)),
        ),
      ),
    );

class _ResourceImportSheet extends ConsumerStatefulWidget {
  const _ResourceImportSheet({required this.goalId});

  final String? goalId;

  @override
  ConsumerState<_ResourceImportSheet> createState() => _ResourceImportSheetState();
}

class _ResourceImportSheetState extends ConsumerState<_ResourceImportSheet> {
  static const _maxPasteLength = 50000;

  final _text = TextEditingController();

  /// Non-null while an import runs; says what is happening.
  String? _busy;
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _run(String busyLabel, Future<ResourceImportResult> Function() action) async {
    setState(() {
      _busy = busyLabel;
      _error = null;
    });
    try {
      final result = await action();
      if (mounted) Navigator.of(context).pop(result);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Couldn’t import those links. Try again.');
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _importText() async {
    final text = _text.text.trim();
    if (text.isEmpty) {
      setState(() => _error = 'Paste at least one link first.');
      return;
    }
    await _run(
      'Saving your links…',
      () => ref.read(resourceImportRepositoryProvider).importText(text, goalId: widget.goalId),
    );
  }

  Future<void> _importFile() async {
    setState(() => _error = null);
    final file = await ref.read(timetableFilePickerProvider).pick();
    if (!mounted || file == null) return;
    await _run(
      'Reading ${file.filename}…',
      () => ref.read(resourceImportRepositoryProvider).importFile(file, goalId: widget.goalId),
    );
  }

  @override
  Widget build(BuildContext context) {
    final busy = _busy != null;
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.md, AppSpacing.lg, AppSpacing.lg),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text('Import links or bookmarks', style: AppTypography.headlineSm)),
              IconButton(
                tooltip: 'Close',
                onPressed: busy ? null : () => Navigator.of(context).pop(),
                icon: const Icon(Symbols.close),
              ),
            ],
          ),
          Text(
            'Paste a reading list, syllabus links, or bookmarks you exported. Every web link becomes a resource.',
            style: AppTypography.bodyMd.copyWith(color: AppColors.textSecondary),
          ),
          if (_error != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Container(
              padding: const EdgeInsets.all(AppSpacing.sm),
              decoration: const BoxDecoration(color: AppColors.errorSubtle, borderRadius: AppRadii.sm),
              child: Text(_error!, style: AppTypography.bodySm.copyWith(color: AppColors.error)),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _text,
            enabled: !busy,
            minLines: 4,
            maxLines: 8,
            maxLength: _maxPasteLength,
            buildCounter: (_, {required currentLength, required isFocused, required maxLength}) => null,
            keyboardType: TextInputType.multiline,
            autocorrect: false,
            decoration: const InputDecoration(
              labelText: 'Links',
              hintText: 'https://fastapi.tiangolo.com/tutorial/\nhttps://docs.python.org/3/',
              alignLabelWithHint: true,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          FilledButton.icon(
            onPressed: busy ? null : _importText,
            icon: const Icon(Symbols.link, size: 18),
            label: const Text('Import links'),
          ),
          const OrDivider(),
          OutlinedButton.icon(
            onPressed: busy ? null : _importFile,
            icon: const Icon(Symbols.upload_file, size: 20),
            label: const Text('Choose PDF or image'),
          ),
          if (busy) ...[
            const SizedBox(height: AppSpacing.md),
            const LinearProgressIndicator(color: AppColors.accent),
            const SizedBox(height: AppSpacing.xs),
            Text(
              _busy!,
              textAlign: TextAlign.center,
              style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary),
            ),
          ],
        ],
      ),
    );
  }
}
