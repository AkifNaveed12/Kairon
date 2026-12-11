import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/networking/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radii.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../data/calendar_repository.dart';
import '../data/timetable_import_repository.dart';

enum _ImportStage { idle, extracting, review }

/// S05 Timetable image/PDF import & extraction review sheet (`planning.md` §28).
/// [replacePrevious]: the new timetable replaces earlier imported classes (Settings → Update my plan).
Future<bool?> showTimetableImportSheet(BuildContext context, {bool replacePrevious = false}) =>
    showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => SafeArea(child: _TimetableImportSheet(replacePrevious: replacePrevious)),
    );

class _TimetableImportSheet extends ConsumerStatefulWidget {
  const _TimetableImportSheet({this.replacePrevious = false});

  final bool replacePrevious;

  @override
  ConsumerState<_TimetableImportSheet> createState() => _TimetableImportSheetState();
}

class _TimetableImportSheetState extends ConsumerState<_TimetableImportSheet> {
  _ImportStage _stage = _ImportStage.idle;
  String? _importId;
  List<ExtractedClassItem> _items = const [];
  List<String> _warnings = const [];
  String? _error;
  bool _deduplicated = false;
  bool _submitting = false;

  Future<void> _pickAndExtract() async {
    setState(() => _error = null);
    final picked = await ref.read(timetableFilePickerProvider).pick();
    if (!mounted || picked == null) return;

    setState(() {
      _stage = _ImportStage.extracting;
      _error = null;
    });
    try {
      final result = await ref.read(timetableImportRepositoryProvider).uploadAndExtract(picked, replacePrevious: widget.replacePrevious);
      if (!mounted) return;
      setState(() {
        _importId = result.importId;
        _items = result.events;
        _warnings = result.errors;
        _deduplicated = result.deduplicated;
        _stage = _ImportStage.review;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _stage = _ImportStage.idle;
        _error = e.message;
      });
    }
  }

  Future<void> _confirm() async {
    final id = _importId;
    final selected = _items.where((i) => i.selected).toList();
    if (id == null || selected.isEmpty) return;

    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await ref
          .read(timetableImportRepositoryProvider)
          .confirm(id, selected, replacePrevious: widget.replacePrevious);
      refreshAfterScheduleChange(ref);
      if (!mounted) return;
      Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = e.message;
      });
    }
  }

  Future<void> _rejectAndClose() async {
    final id = _importId;
    if (id != null && _stage == _ImportStage.review) {
      try {
        await ref.read(timetableImportRepositoryProvider).reject(id);
      } catch (_) {
        // Closing locally should not fail offline.
      }
    }
    if (mounted) Navigator.pop(context, false);
  }

  @override
  Widget build(BuildContext context) {
    final selectedCount = _items.where((i) => i.selected).length;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        AppSpacing.lg + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: Text('Import timetable', style: AppTypography.headlineSm)),
                IconButton(
                  onPressed: _submitting ? null : _rejectAndClose,
                  tooltip: 'Close',
                  icon: const Icon(Symbols.close, size: 20),
                ),
              ],
            ),
            if (_error != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: const BoxDecoration(color: AppColors.errorSubtle, borderRadius: AppRadii.md),
                child: Text(_error!, style: AppTypography.bodySm.copyWith(color: AppColors.error)),
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            ...switch (_stage) {
              _ImportStage.idle => [
                Center(
                  child: Container(
                    width: 64,
                    height: 64,
                    decoration: const BoxDecoration(color: AppColors.surfaceElevated, shape: BoxShape.circle),
                    child: const Icon(Symbols.upload_file, size: 30, color: AppColors.accent),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Choose a timetable screenshot, photo, PDF, Excel or CSV file (max 10 MB). Nothing is saved until you review.',
                  textAlign: TextAlign.center,
                  style: AppTypography.bodyMd.copyWith(color: AppColors.textSecondary),
                ),
                if (widget.replacePrevious) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'When you confirm, this timetable replaces your current classes. Routines stay.',
                    textAlign: TextAlign.center,
                    style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary),
                  ),
                ],
                const SizedBox(height: AppSpacing.lg),
                FilledButton.icon(
                  onPressed: _pickAndExtract,
                  icon: const Icon(Symbols.upload, size: 20),
                  label: const Text('Choose file'),
                ),
              ],
              _ImportStage.extracting => [
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: AppSpacing.xl),
                  child: Center(child: CircularProgressIndicator(color: AppColors.accent)),
                ),
                Text(
                  'Reading classes and checking conflicts…',
                  textAlign: TextAlign.center,
                  style: AppTypography.bodyMd,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Photos can take a minute or two. Keep this open.',
                  textAlign: TextAlign.center,
                  style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary),
                ),
                const SizedBox(height: AppSpacing.md),
              ],
              _ImportStage.review => [
                Text(
                  _items.isEmpty
                      ? 'No classes detected'
                      : 'Found ${_items.length} class${_items.length == 1 ? '' : 'es'}${_deduplicated ? ' (cached import)' : ''}',
                  style: AppTypography.labelLg.copyWith(fontWeight: FontWeight.w600),
                ),
                if (_warnings.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(_warnings.join(' '), style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary)),
                ],
                const SizedBox(height: AppSpacing.sm),
                if (_items.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
                    child: OutlinedButton(
                      onPressed: () => setState(() => _stage = _ImportStage.idle),
                      child: const Text('Try another file'),
                    ),
                  )
                else
                  Flexible(
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: _items.length,
                      separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
                      itemBuilder: (_, idx) {
                        final item = _items[idx];
                        return Material(
                          color: item.hasConflict ? AppColors.errorSubtle : AppColors.surfaceElevated,
                          borderRadius: AppRadii.md,
                          clipBehavior: Clip.antiAlias,
                          child: CheckboxListTile(
                            value: item.selected,
                            activeColor: AppColors.accent,
                            controlAffinity: ListTileControlAffinity.leading,
                            onChanged: _submitting
                                ? null
                                : (val) => setState(() {
                                    _items = [
                                      for (var i = 0; i < _items.length; i++)
                                        i == idx ? _items[i].copyWith(selected: val ?? false) : _items[i],
                                    ];
                                  }),
                            title: Text(item.title, style: AppTypography.labelLg.copyWith(fontWeight: FontWeight.w600)),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${item.weekdayLabel} · ${item.startTime}–${item.endTime}'
                                  '${item.location != null ? ' · ${item.location}' : ''}',
                                  style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary),
                                ),
                                if (item.hasConflict)
                                  Text(
                                    item.conflicts.first,
                                    style: AppTypography.bodySm.copyWith(color: AppColors.error, fontWeight: FontWeight.w600),
                                  ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                const SizedBox(height: AppSpacing.lg),
                FilledButton(
                  onPressed: _submitting || selectedCount == 0 ? null : _confirm,
                  child: Text(_submitting ? 'Adding classes…' : 'Add $selectedCount class${selectedCount == 1 ? '' : 'es'}'),
                ),
                const SizedBox(height: AppSpacing.xs),
                TextButton(
                  onPressed: _submitting ? null : _rejectAndClose,
                  style: TextButton.styleFrom(foregroundColor: AppColors.error),
                  child: const Text('Discard'),
                ),
              ],
            },
          ],
        ),
      ),
    );
  }
}
