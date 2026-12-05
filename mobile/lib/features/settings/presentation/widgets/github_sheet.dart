import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/networking/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../shared/widgets/kairon_sheet.dart';
import '../../../goals/data/goals_repository.dart';
import '../../../goals/domain/goal_models.dart';
import '../../data/integrations_repository.dart';
import 'integration_status_card.dart';

/// Settings → GitHub (planning.md §31): connect, choose repos per goal, sync commits as activity evidence.
Future<void> showGitHubSheet(BuildContext context) => showKaironSheet<void>(
  context,
  title: 'GitHub',
  intro: 'Optional. Kairon reads your commits in the repos you link to a goal. Commits show activity, not mastery.',
  builder: (_) => const _GitHubBody(),
);

class _GitHubBody extends ConsumerStatefulWidget {
  const _GitHubBody();

  @override
  ConsumerState<_GitHubBody> createState() => _GitHubBodyState();
}

class _GitHubBodyState extends ConsumerState<_GitHubBody> {
  bool _busy = false;
  String? _message;
  bool _isError = false;

  Future<void> _run(Future<String?> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = null;
      _isError = false;
    });
    try {
      final msg = await action();
      if (mounted) setState(() => _message = msg);
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _message = e.message;
          _isError = true;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<String?> _connect() async {
    final url = await ref.read(integrationsProvider.notifier).connectGitHub();
    final launched = await ref.read(externalUrlLauncherProvider)(Uri.parse(url));
    _isError = !launched;
    return launched
        ? 'Finish authorization in your browser, then tap Refresh status.'
        : 'Open the authorization link in your browser to finish connecting.';
  }

  Future<String?> _sync() async {
    final res = await ref.read(integrationsProvider.notifier).syncGitHub();
    switch (res.status) {
      case 'completed':
        final missing = res.missingRepos.isEmpty ? '' : ' Not found: ${res.missingRepos.join(', ')}.';
        return '${res.imported} new ${res.imported == 1 ? 'commit' : 'commits'}.$missing';
      case 'queued':
        return 'Sync is still running. Check back in a minute.';
      default:
        _isError = true;
        return 'GitHub couldn’t be reached right now. Your plan is unaffected.';
    }
  }

  Future<String?> _disconnect() async {
    await ref.read(integrationsProvider.notifier).disconnectGitHub();
    if (mounted) Navigator.of(context).pop();
    return null;
  }

  Future<void> _editLinks(GoalItem goal, List<String> current) async {
    final saved = await showKaironSheet<bool>(
      context,
      title: 'Repos for ${goal.shortTitle}',
      intro: 'Commits you push to these repos count as activity for this goal.',
      builder: (_) => _RepoPicker(goalId: goal.id, initial: current),
    );
    if (saved == true) ref.invalidate(githubLinksProvider);
  }

  @override
  Widget build(BuildContext context) {
    final item = _item(ref);
    final live = item.isConnected || item.hasError;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        IntegrationStatusCard(item: item, icon: Symbols.code),
        if (_message != null) ...[
          const SizedBox(height: AppSpacing.md),
          IntegrationMessage(_message!, isError: _isError),
        ],
        if (live) ...[
          const SizedBox(height: AppSpacing.lg),
          const FieldLabel('Repos per goal'),
          _GoalLinks(onEdit: _editLinks),
        ],
        const SizedBox(height: AppSpacing.lg),
        if (live)
          FilledButton.icon(
            onPressed: _busy ? null : () => _run(_sync),
            icon: const Icon(Symbols.sync, size: 20),
            label: Text(_busy ? 'Syncing…' : 'Sync now'),
          )
        else ...[
          FilledButton.icon(
            onPressed: _busy ? null : () => _run(_connect),
            icon: const Icon(Symbols.link, size: 20),
            label: Text(item.needsReauth ? 'Reconnect GitHub' : 'Connect GitHub'),
          ),
          const SizedBox(height: AppSpacing.xs),
          OutlinedButton(
            onPressed: _busy
                ? null
                : () => _run(() async {
                    await ref.read(integrationsProvider.notifier).refresh();
                    return null;
                  }),
            child: const Text('Refresh status'),
          ),
        ],
        if (live || item.needsReauth) ...[
          const SizedBox(height: AppSpacing.xs),
          TextButton(
            onPressed: _busy ? null : () => _run(_disconnect),
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: const Text('Disconnect'),
          ),
        ],
      ],
    );
  }

  static IntegrationStatusItem _item(WidgetRef ref) =>
      ref.watch(integrationsProvider).value?.where((i) => i.provider == 'github').firstOrNull ??
      const IntegrationStatusItem(provider: 'github', status: 'disconnected');
}

class _GoalLinks extends ConsumerWidget {
  const _GoalLinks({required this.onEdit});
  final void Function(GoalItem goal, List<String> repos) onEdit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final goals = (ref.watch(goalsProvider).value ?? const <GoalItem>[])
        .where((g) => g.status == GoalStatus.active)
        .toList();
    final links = ref.watch(githubLinksProvider).value ?? const <GitHubRepoLink>[];
    if (goals.isEmpty) {
      return Text(
        'Add an active goal to link repos to it.',
        style: AppTypography.bodyMd.copyWith(color: AppColors.textSecondary),
      );
    }
    return Column(
      children: [
        for (final goal in goals)
          Builder(
            builder: (context) {
              final repos = [
                for (final l in links)
                  if (l.goalId == goal.id) l.repo,
              ];
              return ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(goal.title, style: AppTypography.labelLg),
                subtitle: Text(
                  repos.isEmpty ? 'No repos linked' : repos.join(', '),
                  style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary),
                ),
                trailing: const Icon(Symbols.chevron_right),
                onTap: () => onEdit(goal, repos),
              );
            },
          ),
      ],
    );
  }
}

class _RepoPicker extends ConsumerStatefulWidget {
  const _RepoPicker({required this.goalId, required this.initial});
  final String goalId;
  final List<String> initial;

  @override
  ConsumerState<_RepoPicker> createState() => _RepoPickerState();
}

class _RepoPickerState extends ConsumerState<_RepoPicker> {
  late final _selected = {...widget.initial};
  late final Future<List<String>> _repos = ref.read(integrationsRepositoryProvider).fetchGitHubRepos();
  bool _busy = false;
  String? _error;

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(integrationsRepositoryProvider).setGitHubLinks(widget.goalId, _selected.toList());
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (e) {
      setState(() {
        _busy = false;
        _error = e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<String>>(
    future: _repos,
    builder: (context, snap) {
      if (snap.hasError) {
        final err = snap.error;
        return FormErrorText(err is ApiException ? err.message : 'Couldn’t load your repositories.');
      }
      if (!snap.hasData) return const Center(child: CircularProgressIndicator());
      final repos = {...snap.data!, ..._selected}.toList();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (repos.isEmpty)
            Text('No repositories found on your account.', style: AppTypography.bodyMd)
          else
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                for (final r in repos)
                  SheetChoiceChip(
                    label: r,
                    selected: _selected.contains(r),
                    onTap: () => setState(() => _selected.contains(r) ? _selected.remove(r) : _selected.add(r)),
                  ),
              ],
            ),
          if (_error != null) ...[const SizedBox(height: AppSpacing.lg), FormErrorText(_error!)],
          const SizedBox(height: AppSpacing.xl),
          SheetSubmitButton(label: 'Save repos', busy: _busy, onPressed: _selected.length > 20 ? null : _save),
        ],
      );
    },
  );
}
