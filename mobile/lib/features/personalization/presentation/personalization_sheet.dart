import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/networking/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radii.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../shared/widgets/kairon_sheet.dart';
import '../../profile/data/profile_repository.dart';
import '../data/personalization_repository.dart';

Future<void> showPersonalizationSheet(BuildContext context) =>
    showKaironSheet<void>(context, title: 'Adaptive personalization', builder: (_) => const _PersonalizationSheet());

class _PersonalizationSheet extends ConsumerStatefulWidget {
  const _PersonalizationSheet();

  @override
  ConsumerState<_PersonalizationSheet> createState() => _PersonalizationSheetState();
}

class _PersonalizationSheetState extends ConsumerState<_PersonalizationSheet> {
  bool _busy = false;
  String? _error;

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
      ref.invalidate(personalizationProvider);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final asyncState = ref.watch(personalizationProvider);
    final data = asyncState.value;
    if (data == null) {
      return asyncState.hasError
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const FormErrorText('Couldn’t load personalization insights.'),
                const SizedBox(height: AppSpacing.sm),
                OutlinedButton.icon(
                  onPressed: () => ref.invalidate(personalizationProvider),
                  icon: const Icon(Symbols.refresh, size: 18),
                  label: const Text('Retry'),
                ),
              ],
            )
          : const Center(child: CircularProgressIndicator());
    }
    final repo = ref.read(personalizationRepositoryProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text('Learn from session habits', style: AppTypography.bodyMd),
          subtitle: Text(
            'Softly favors windows where you finish consistently. Hard rules always win.',
            style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary),
          ),
          value: data.enabled,
          onChanged: _busy ? null : (on) => _run(() => repo.setEnabled(enabled: on)),
        ),
        const SizedBox(height: AppSpacing.md),
        if (data.signals.isEmpty)
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(color: AppColors.surfaceElevated, borderRadius: AppRadii.md),
            child: Text(
              'Complete at least 5 sessions to unlock personalized pace and time-window insights.',
              style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary),
            ),
          )
        else ...[
          Text('Observed habits', style: AppTypography.labelLg),
          const SizedBox(height: AppSpacing.sm),
          for (final signal in data.signals) ...[
            _SignalRow(signal: signal),
            const SizedBox(height: AppSpacing.sm),
          ],
        ],
        if (data.proposals.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          Text('Suggestions for your plan', style: AppTypography.labelLg),
          const SizedBox(height: AppSpacing.sm),
          for (final prop in data.proposals) ...[
            _ProposalCard(
              proposal: prop,
              busy: _busy,
              onAccept: () => _run(() async {
                await repo.acceptProposal(prop.id);
                ref.invalidate(profileProvider);
              }),
              onReject: () => _run(() => repo.rejectProposal(prop.id)),
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
        ],
        if (_error != null) ...[const SizedBox(height: AppSpacing.sm), FormErrorText(_error!)],
        const SizedBox(height: AppSpacing.md),
        OutlinedButton.icon(
          onPressed: _busy || !data.enabled ? null : () => _run(repo.recompute),
          icon: const Icon(Symbols.refresh, size: 18),
          label: const Text('Refresh insights'),
        ),
      ],
    );
  }
}

class _SignalRow extends StatelessWidget {
  const _SignalRow({required this.signal});
  final BehaviorSignal signal;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated,
        borderRadius: AppRadii.md,
        border: Border.all(color: AppColors.dividerSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(signal.label, style: AppTypography.labelLg)),
              const SizedBox(width: AppSpacing.sm),
              Flexible(
                child: Text(
                  '${signal.sampleCount} sessions · ${signal.confidence}',
                  textAlign: TextAlign.end,
                  style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(signal.summary, style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary)),
        ],
      ),
    );
  }
}

class _ProposalCard extends StatelessWidget {
  const _ProposalCard({
    required this.proposal,
    required this.busy,
    required this.onAccept,
    required this.onReject,
  });

  final PersonalizationProposal proposal;
  final bool busy;
  final VoidCallback onAccept;
  final VoidCallback onReject;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.accentSubtle,
        borderRadius: AppRadii.md,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(proposal.title, style: AppTypography.labelLg),
          const SizedBox(height: 4),
          Text(proposal.explanation, style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary)),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Expanded(child: FilledButton(onPressed: busy ? null : onAccept, child: const Text('Apply'))),
              const SizedBox(width: AppSpacing.sm),
              Expanded(child: OutlinedButton(onPressed: busy ? null : onReject, child: const Text('Dismiss'))),
            ],
          ),
        ],
      ),
    );
  }
}
