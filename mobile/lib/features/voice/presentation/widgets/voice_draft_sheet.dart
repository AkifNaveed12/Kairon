import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/networking/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../data/voice_recorder.dart';
import '../../data/voice_repository.dart';

enum VoiceSheetStage { idle, listening, processing, preview, permissionDenied, manualFallback }

@immutable
class VoiceDraftResult {
  const VoiceDraftResult({
    required this.title,
    required this.description,
    this.proposal,
  });

  final String title;
  final String description;
  final VoiceProposal? proposal;
}

/// Modal voice-drafting sheet (planning.md §27: Idle → Listening → Processing → Preview → Confirm).
Future<VoiceDraftResult?> showVoiceDraftSheet(
  BuildContext context, {
  String? goalId,
  String contextHint = 'roadmap_draft',
  bool persistOnConfirm = false,
}) => showModalBottomSheet<VoiceDraftResult>(
  context: context,
  isScrollControlled: true,
  backgroundColor: AppColors.surface,
  shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
  builder: (_) => SafeArea(
    child: SingleChildScrollView(
      child: _VoiceDraftSheet(
        goalId: goalId,
        contextHint: contextHint,
        persistOnConfirm: persistOnConfirm,
      ),
    ),
  ),
);

class _VoiceDraftSheet extends ConsumerStatefulWidget {
  const _VoiceDraftSheet({
    required this.goalId,
    required this.contextHint,
    required this.persistOnConfirm,
  });

  final String? goalId;
  final String contextHint;
  final bool persistOnConfirm;

  @override
  ConsumerState<_VoiceDraftSheet> createState() => _VoiceDraftSheetState();
}

class _VoiceDraftSheetState extends ConsumerState<_VoiceDraftSheet> {
  static const int _maxSeconds = 120;

  // Created in initState: a lazy `late final` was first read inside dispose() on the typed path,
  // which uses `ref` after unmount and throws.
  late final VoiceRecorder _recorder;
  final TextEditingController _manualCtrl = TextEditingController();
  final TextEditingController _titleCtrl = TextEditingController();
  final TextEditingController _draftCtrl = TextEditingController();

  VoiceSheetStage _stage = VoiceSheetStage.idle;
  VoiceProposal? _proposal;
  String _processingLabel = 'Transcribing and structuring your draft…';
  String? _error;
  int _elapsedSeconds = 0;
  Timer? _timer;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _recorder = ref.read(voiceRecorderFactoryProvider)();
  }

  @override
  void dispose() {
    _timer?.cancel();
    unawaited(_recorder.dispose());
    _manualCtrl.dispose();
    _titleCtrl.dispose();
    _draftCtrl.dispose();
    super.dispose();
  }

  Future<void> _startListening() async {
    setState(() => _error = null);
    final allowed = await _recorder.hasPermission();
    if (!mounted) return;
    if (!allowed) {
      setState(() => _stage = VoiceSheetStage.permissionDenied);
      return;
    }

    try {
      await _recorder.start();
      if (!mounted) return;
      _timer?.cancel();
      setState(() {
        _elapsedSeconds = 0;
        _stage = VoiceSheetStage.listening;
      });
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        if (_elapsedSeconds + 1 >= _maxSeconds) {
          unawaited(_finishListening());
        } else {
          setState(() => _elapsedSeconds++);
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _stage = VoiceSheetStage.manualFallback;
        _error = 'Microphone unavailable here. Type or paste your draft instead.';
      });
    }
  }

  Future<void> _finishListening() async {
    _timer?.cancel();
    setState(() {
      _stage = VoiceSheetStage.processing;
      _processingLabel = 'Transcribing and structuring your draft…';
      _error = null;
    });
    try {
      final bytes = await _recorder.stop();
      if (isSilentPcm16Wav(bytes)) {
        if (!mounted) return;
        setState(() {
          _stage = VoiceSheetStage.idle;
          _error = 'We didn’t pick up any sound. Check that your microphone is on and not muted, or type instead.';
        });
        return;
      }
      final repo = ref.read(voiceRepositoryProvider);
      final transcript = await repo.transcribe(bytes, durationSeconds: _elapsedSeconds.clamp(1, _maxSeconds).toDouble());
      final proposal = await repo.parseTranscript(
        transcript,
        goalId: widget.goalId,
        contextHint: widget.contextHint,
      );
      if (!mounted) return;
      _showPreview(proposal);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _stage = VoiceSheetStage.idle;
        _error = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _stage = VoiceSheetStage.idle;
        _error = 'Couldn’t process that audio clip. Try again or type instead.';
      });
    }
  }

  Future<void> _cancelListening() async {
    _timer?.cancel();
    await _recorder.cancel();
    if (!mounted) return;
    setState(() {
      _elapsedSeconds = 0;
      _stage = VoiceSheetStage.idle;
    });
  }

  Future<void> _parseManualText() async {
    final text = _manualCtrl.text.trim();
    if (text.length < 2) {
      setState(() => _error = 'Write at least a few words first.');
      return;
    }
    setState(() {
      _stage = VoiceSheetStage.processing;
      _processingLabel = 'Structuring your draft…';
      _error = null;
    });
    try {
      final proposal = await ref.read(voiceRepositoryProvider).parseTranscript(
        text,
        goalId: widget.goalId,
        contextHint: widget.contextHint,
      );
      if (!mounted) return;
      _showPreview(proposal);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _stage = VoiceSheetStage.manualFallback;
        _error = e.message;
      });
    }
  }

  void _showPreview(VoiceProposal proposal) {
    _titleCtrl.text = proposal.title;
    _draftCtrl.text = (proposal.description != null && proposal.description!.trim().isNotEmpty)
        ? proposal.description!
        : proposal.summary;
    setState(() {
      _proposal = proposal;
      _stage = VoiceSheetStage.preview;
      _error = null;
    });
  }

  Future<void> _discardAndClose() async {
    final proposal = _proposal;
    if (proposal != null) {
      try {
        await ref.read(voiceRepositoryProvider).rejectProposal(proposal.proposalId);
      } catch (_) {
        // Closing locally must never trap the user if offline.
      }
    }
    if (mounted) Navigator.pop(context);
  }

  Future<void> _confirm() async {
    final title = _titleCtrl.text.trim();
    final desc = _draftCtrl.text.trim();
    if (desc.isEmpty && title.isEmpty) {
      setState(() => _error = 'Enter a draft summary before continuing.');
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    final proposal = _proposal;
    try {
      if (widget.persistOnConfirm && proposal != null) {
        await ref.read(voiceRepositoryProvider).confirmProposal(
          proposal.proposalId,
          title: title.isEmpty ? null : title,
          description: desc.isEmpty ? null : desc,
          goalId: widget.goalId,
        );
      }
      if (!mounted) return;
      Navigator.pop(
        context,
        VoiceDraftResult(
          title: title.isEmpty ? desc : title,
          description: desc.isEmpty ? title : desc,
          proposal: proposal,
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = e.message;
      });
    }
  }

  String _formatClock(int seconds) {
    final m = (seconds ~/ 60).toString().padLeft(2, '0');
    final s = (seconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  String _intentLabel(String type) => switch (type) {
    'goal' => 'Goal draft',
    'task' => 'Task draft',
    'availability' => 'Schedule window',
    _ => 'Roadmap draft',
  };

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        AppSpacing.lg + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text('Voice draft', style: AppTypography.headlineSm)),
              IconButton(
                onPressed: _submitting ? null : _discardAndClose,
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
            VoiceSheetStage.idle => [
              Center(
                child: Container(
                  width: 64,
                  height: 64,
                  decoration: const BoxDecoration(color: AppColors.accentSubtle, shape: BoxShape.circle),
                  child: const Icon(Symbols.mic, size: 30, color: AppColors.accent),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Speak your plan naturally. Kairon turns it into a structured draft you review before saving.',
                textAlign: TextAlign.center,
                style: AppTypography.bodyMd.copyWith(color: AppColors.textSecondary),
              ),
              const SizedBox(height: AppSpacing.lg),
              FilledButton.icon(
                onPressed: _startListening,
                icon: const Icon(Symbols.mic, size: 20),
                label: const Text('Start speaking'),
              ),
              const SizedBox(height: AppSpacing.xs),
              TextButton(
                onPressed: () => setState(() {
                  _error = null;
                  _stage = VoiceSheetStage.manualFallback;
                }),
                child: const Text('Type instead'),
              ),
            ],
            VoiceSheetStage.listening => [
              Center(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    color: AppColors.accentSubtle,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.accent, width: 2),
                  ),
                  child: const Icon(Symbols.graphic_eq, size: 32, color: AppColors.accent),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Listening… ${_formatClock(_elapsedSeconds)} / 02:00',
                textAlign: TextAlign.center,
                style: AppTypography.headlineSm.copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Describe stages, milestones, or hours per week.',
                textAlign: TextAlign.center,
                style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary),
              ),
              const SizedBox(height: AppSpacing.lg),
              FilledButton.icon(
                onPressed: _finishListening,
                icon: const Icon(Symbols.stop, size: 20),
                label: const Text('Done speaking'),
              ),
              const SizedBox(height: AppSpacing.xs),
              TextButton(onPressed: _cancelListening, child: const Text('Cancel')),
            ],
            VoiceSheetStage.processing => [
              const Padding(
                padding: EdgeInsets.symmetric(vertical: AppSpacing.xl),
                child: Center(child: CircularProgressIndicator(color: AppColors.accent)),
              ),
              Text(_processingLabel, textAlign: TextAlign.center, style: AppTypography.bodyMd),
              const SizedBox(height: AppSpacing.md),
            ],
            VoiceSheetStage.permissionDenied => [
              Center(
                child: Container(
                  width: 56,
                  height: 56,
                  decoration: const BoxDecoration(color: AppColors.surfaceElevated, shape: BoxShape.circle),
                  child: const Icon(Symbols.mic_off, size: 26, color: AppColors.textSecondary),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Microphone permission denied',
                textAlign: TextAlign.center,
                style: AppTypography.labelLg.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Enable microphone access in device settings, or type your draft below.',
                textAlign: TextAlign.center,
                style: AppTypography.bodyMd.copyWith(color: AppColors.textSecondary),
              ),
              const SizedBox(height: AppSpacing.lg),
              FilledButton(
                onPressed: () => setState(() {
                  _error = null;
                  _stage = VoiceSheetStage.manualFallback;
                }),
                child: const Text('Type draft instead'),
              ),
              const SizedBox(height: AppSpacing.xs),
              TextButton(onPressed: _startListening, child: const Text('Try microphone again')),
            ],
            VoiceSheetStage.manualFallback => [
              TextField(
                controller: _manualCtrl,
                minLines: 3,
                maxLines: 5,
                maxLength: 2000,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  hintText: 'e.g. Learn FastAPI over 6 weeks: start with routing, then Postgres, then deploy.',
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              FilledButton(onPressed: _parseManualText, child: const Text('Structure draft')),
              const SizedBox(height: AppSpacing.xs),
              TextButton(
                onPressed: () => setState(() {
                  _error = null;
                  _stage = VoiceSheetStage.idle;
                }),
                child: const Text('Use microphone instead'),
              ),
            ],
            VoiceSheetStage.preview => [
              if (_proposal != null)
                Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 4),
                    decoration: const BoxDecoration(color: AppColors.accentSubtle, borderRadius: AppRadii.full),
                    child: Text(
                      _intentLabel(_proposal!.intentType),
                      style: AppTypography.labelMd.copyWith(color: AppColors.accent, fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
              if (_proposal?.needsClarification == true && _proposal?.clarificationQuestion != null) ...[
                const SizedBox(height: AppSpacing.sm),
                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: const BoxDecoration(color: AppColors.surfaceElevated, borderRadius: AppRadii.md),
                  child: Text(
                    _proposal!.clarificationQuestion!,
                    style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary),
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: _titleCtrl,
                enabled: !_submitting,
                decoration: const InputDecoration(labelText: 'Title'),
              ),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                controller: _draftCtrl,
                enabled: !_submitting,
                minLines: 3,
                maxLines: 5,
                decoration: const InputDecoration(labelText: 'Draft description'),
              ),
              const SizedBox(height: AppSpacing.lg),
              FilledButton(
                onPressed: _submitting ? null : _confirm,
                child: Text(_submitting ? 'Applying…' : 'Use this draft'),
              ),
              const SizedBox(height: AppSpacing.xs),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                children: [
                  TextButton(
                    onPressed: _submitting
                        ? null
                        : () => setState(() {
                            _stage = VoiceSheetStage.idle;
                            _error = null;
                          }),
                    child: const Text('Record again'),
                  ),
                  TextButton(
                    onPressed: _submitting ? null : _discardAndClose,
                    style: TextButton.styleFrom(foregroundColor: AppColors.error),
                    child: const Text('Discard'),
                  ),
                ],
              ),
            ],
          },
        ],
      ),
    );
  }
}
