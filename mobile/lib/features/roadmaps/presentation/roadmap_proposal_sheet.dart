import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/networking/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radii.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../schedule/data/timetable_import_repository.dart';
import '../data/roadmap_ai_repository.dart';

enum _ProposalStage { input, extracting, review }

/// Opens S07's AI roadmap extraction & proposal review sheet (planning.md §29).
Future<RoadmapApplyResult?> showRoadmapProposalSheet(
  BuildContext context, {
  String? goalId,
  String? goalTitle,
  String initialText = '',
  bool autoStartFromText = false,
}) => showModalBottomSheet<RoadmapApplyResult>(
  context: context,
  isScrollControlled: true,
  backgroundColor: AppColors.surface,
  shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
  builder: (_) => SafeArea(
    child: Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: _RoadmapProposalSheet(
        goalId: goalId,
        goalTitle: goalTitle,
        initialText: initialText,
        autoStartFromText: autoStartFromText,
      ),
    ),
  ),
);

class _RoadmapProposalSheet extends ConsumerStatefulWidget {
  const _RoadmapProposalSheet({
    required this.goalId,
    required this.goalTitle,
    required this.initialText,
    required this.autoStartFromText,
  });

  final String? goalId;
  final String? goalTitle;
  final String initialText;
  final bool autoStartFromText;

  @override
  ConsumerState<_RoadmapProposalSheet> createState() => _RoadmapProposalSheetState();
}

class _RoadmapProposalSheetState extends ConsumerState<_RoadmapProposalSheet> {
  late final TextEditingController _textCtrl = TextEditingController(text: widget.initialText);
  final TextEditingController _urlCtrl = TextEditingController();
  final TextEditingController _titleCtrl = TextEditingController();
  final TextEditingController _descCtrl = TextEditingController();

  late _ProposalStage _stage =
      widget.autoStartFromText && widget.initialText.trim().isNotEmpty ? _ProposalStage.extracting : _ProposalStage.input;
  PickedTimetableFile? _pickedFile;
  RoadmapProposal? _proposal;
  List<ProposedRoadmapItem> _items = const [];
  String? _error;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    if (_stage == _ProposalStage.extracting) {
      unawaited(Future.microtask(() => _runExtraction(text: widget.initialText.trim())));
    }
  }

  @override
  void dispose() {
    _textCtrl.dispose();
    _urlCtrl.dispose();
    _titleCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickFile() async {
    setState(() => _error = null);
    final file = await ref.read(timetableFilePickerProvider).pick();
    if (!mounted || file == null) return;
    setState(() => _pickedFile = file);
    await _runExtraction(file: file);
  }

  Future<void> _runExtraction({String? text, String? sourceUrl, PickedTimetableFile? file}) async {
    final trimmedText = (text ?? _textCtrl.text).trim();
    final trimmedUrl = (sourceUrl ?? _urlCtrl.text).trim();
    final chosenFile = file ?? _pickedFile;

    if (trimmedText.isEmpty && trimmedUrl.isEmpty && chosenFile == null) {
      setState(() {
        _stage = _ProposalStage.input;
        _error = 'Paste notes, add a link, or attach a syllabus PDF/image.';
      });
      return;
    }

    setState(() {
      _stage = _ProposalStage.extracting;
      _error = null;
    });

    try {
      final proposal = await ref.read(roadmapAiRepositoryProvider).extractRoadmap(
        goalId: widget.goalId,
        goal: widget.goalTitle,
        text: trimmedText.isEmpty ? null : trimmedText,
        sourceUrl: trimmedUrl.isEmpty ? null : trimmedUrl,
        file: chosenFile,
      );
      if (!mounted) return;
      _titleCtrl.text = proposal.title;
      _descCtrl.text = proposal.description ?? trimmedText;
      setState(() {
        _proposal = proposal;
        _items = proposal.items;
        _stage = _ProposalStage.review;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _stage = _ProposalStage.input;
        _error = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _stage = _ProposalStage.input;
        _error = 'Could not generate roadmap stages. Try again.';
      });
    }
  }

  Future<void> _confirm() async {
    final proposal = _proposal;
    if (proposal == null || _submitting) return;
    final selected = [for (final item in _items) if (item.selected) item.ref];
    if (selected.isEmpty) return;

    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final title = _titleCtrl.text.trim();
      final desc = _descCtrl.text.trim();
      final result = await ref.read(roadmapAiRepositoryProvider).confirmProposal(
        proposalId: proposal.proposalId,
        title: title.isEmpty ? proposal.title : title,
        description: desc.isEmpty ? null : (desc.length > 400 ? desc.substring(0, 400) : desc),
        goalId: widget.goalId,
        goalTitle: widget.goalTitle,
        selectedRefs: selected,
      );
      if (!mounted) return;
      Navigator.of(context).pop(result);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = e.message;
      });
    } catch (_) {
      // Any other failure must re-enable the buttons; a stuck "Saving roadmap…" left users unable to continue.
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = 'Couldn’t save this roadmap. Try again.';
      });
    }
  }

  Future<void> _discardAndClose() async {
    final proposal = _proposal;
    if (_submitting) return;
    setState(() => _submitting = true);
    if (proposal != null) {
      try {
        await ref.read(roadmapAiRepositoryProvider).rejectProposal(proposal.proposalId);
      } catch (_) {}
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final selectedCount = _items.where((i) => i.selected).length;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.85;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.md, AppSpacing.lg, AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: Text('AI roadmap proposal', style: AppTypography.headlineSm)),
                IconButton(
                  tooltip: 'Close',
                  onPressed: _submitting ? null : () => Navigator.of(context).pop(),
                  icon: const Icon(Symbols.close),
                ),
              ],
            ),
            if (_error != null) ...[
              const SizedBox(height: AppSpacing.xs),
              Container(
                padding: const EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(color: AppColors.errorSubtle, borderRadius: AppRadii.sm),
                child: Text(_error!, style: AppTypography.bodySm.copyWith(color: AppColors.error)),
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            ...switch (_stage) {
              _ProposalStage.input => [
                Text(
                  'Upload a syllabus PDF or image, or paste your curriculum notes and link for Kairon to organize.',
                  style: AppTypography.bodyMd.copyWith(color: AppColors.textSecondary),
                ),
                const SizedBox(height: AppSpacing.md),
                OutlinedButton.icon(
                  onPressed: _pickFile,
                  icon: const Icon(Symbols.upload_file, size: 20),
                  label: Text(_pickedFile == null ? 'Choose PDF or syllabus image' : _pickedFile!.filename),
                ),
                const SizedBox(height: AppSpacing.md),
                TextField(
                  controller: _urlCtrl,
                  keyboardType: TextInputType.url,
                  decoration: const InputDecoration(labelText: 'Curriculum URL (optional)', hintText: 'https://...'),
                ),
                const SizedBox(height: AppSpacing.sm),
                TextField(
                  controller: _textCtrl,
                  minLines: 3,
                  maxLines: 5,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Topics or syllabus notes',
                    hintText: 'e.g. Week 1 HTTP, Week 2 FastAPI, Week 3 Postgres…',
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                FilledButton.icon(
                  onPressed: () => _runExtraction(),
                  icon: const Icon(Symbols.auto_awesome, size: 18),
                  label: const Text('Arrange into stages'),
                ),
              ],
              _ProposalStage.extracting => [
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: AppSpacing.xl),
                  child: Center(child: CircularProgressIndicator(color: AppColors.accent)),
                ),
                Text(
                  'Organizing stages, estimates, and links…',
                  textAlign: TextAlign.center,
                  style: AppTypography.bodyMd,
                ),
                const SizedBox(height: AppSpacing.md),
              ],
              _ProposalStage.review => [
                Text(_proposal!.summary, style: AppTypography.bodyMd),
                if (_proposal!.needsClarification && _proposal!.clarificationQuestion != null) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    decoration: BoxDecoration(color: AppColors.accentSubtle, borderRadius: AppRadii.sm),
                    child: Text(_proposal!.clarificationQuestion!, style: AppTypography.bodySm),
                  ),
                ],
                const SizedBox(height: AppSpacing.sm),
                TextField(
                  controller: _titleCtrl,
                  maxLength: 120,
                  decoration: const InputDecoration(labelText: 'Roadmap title', counterText: ''),
                ),
                const SizedBox(height: AppSpacing.sm),
                if (_items.isEmpty)
                  OutlinedButton(
                    onPressed: () => setState(() => _stage = _ProposalStage.input),
                    child: const Text('Edit input & try again'),
                  )
                else
                  Flexible(
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: _items.length,
                      separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.xs),
                      itemBuilder: (_, idx) {
                        final item = _items[idx];
                        final isChild = item.parentRef != null;
                        return Padding(
                          padding: EdgeInsets.only(left: isChild ? AppSpacing.md : 0),
                          child: Material(
                            color: AppColors.surfaceElevated,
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
                              subtitle: (item.estimatedMinutes != null || item.dependsOn.isNotEmpty)
                                  ? Text(
                                      [
                                        if (item.estimatedMinutes != null) '~${item.estimatedMinutes} min',
                                        if (item.dependsOn.isNotEmpty) 'Follows ${item.dependsOn.join(', ')}',
                                      ].join(' · '),
                                      style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary),
                                    )
                                  : null,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                if (_proposal!.resources.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'Includes ${_proposal!.resources.length} verified study link${_proposal!.resources.length == 1 ? '' : 's'}',
                    style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary),
                  ),
                ],
                const SizedBox(height: AppSpacing.md),
                FilledButton(
                  onPressed: _submitting || selectedCount == 0 ? null : _confirm,
                  child: Text(
                    _submitting ? 'Saving roadmap…' : 'Apply $selectedCount stage${selectedCount == 1 ? '' : 's'}',
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                TextButton(
                  onPressed: _submitting ? null : _discardAndClose,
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
