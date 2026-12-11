import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/networking/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../shared/widgets/kairon_sheet.dart';
import '../../../../shared/widgets/or_divider.dart';
import '../../../goals/data/goals_repository.dart';
import '../../../goals/domain/goal_models.dart';
import '../../../tasks/data/task_repository.dart';
import '../../data/integrations_repository.dart';
import 'integration_status_card.dart';
import 'key_connect_form.dart';

/// Settings → Notion (planning.md §33): import shared pages as resources and database rows as tasks.
Future<void> showNotionSheet(BuildContext context) => showKaironSheet<void>(
  context,
  title: 'Notion',
  intro:
      'Optional. Pages you share with Kairon become resources; rows of a shared database become tasks. '
      'They are copies: Kairon works the same without Notion.',
  builder: (_) => const _NotionBody(),
);

class _NotionBody extends ConsumerStatefulWidget {
  const _NotionBody();

  @override
  ConsumerState<_NotionBody> createState() => _NotionBodyState();
}

class _NotionBodyState extends ConsumerState<_NotionBody> {
  bool _busy = false;
  String? _message;
  bool _isError = false;
  final _selected = <String>{};
  String? _goalId;
  Future<List<NotionItem>>? _items;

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

  Future<String?> _connectWith(String? token) async {
    await ref.read(integrationsProvider.notifier).connectWithToken('notion', token);
    _items = null;
    return token == null ? 'Connected to the Kairon demo workspace.' : 'Connected to your Notion workspace.';
  }

  Future<String?> _import(List<NotionItem> all) async {
    final picked = all.where((i) => _selected.contains(i.id)).toList();
    final res = await ref.read(integrationsRepositoryProvider).importNotion(picked, goalId: _goalId);
    ref
      ..invalidate(integrationsProvider)
      ..invalidate(goalsProvider)
      ..invalidate(tasksProvider);
    switch (res.status) {
      case 'completed':
        _selected.clear();
        _items = null; // refresh the "imported" marks
        final missing = res.missing == 0 ? '' : ' ${res.missing} no longer shared.';
        return '${res.created} new · ${res.updated} updated · ${res.unchanged} unchanged.$missing';
      case 'queued':
        return 'Import is still running. Check back in a minute.';
      case 'reauthorization_required':
        _isError = true;
        return 'Notion access was revoked. Reconnect to import.';
      default:
        _isError = true;
        return 'Notion couldn’t be reached right now. Nothing was changed.';
    }
  }

  @override
  Widget build(BuildContext context) {
    final item =
        ref.watch(integrationsProvider).value?.where((i) => i.provider == 'notion').firstOrNull ??
        const IntegrationStatusItem(provider: 'notion', status: 'disconnected');
    final live = item.isConnected || item.hasError;
    if (live) _items ??= ref.read(integrationsRepositoryProvider).fetchNotionItems();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        IntegrationStatusCard(item: item, icon: Symbols.description),
        if (_message != null) ...[
          const SizedBox(height: AppSpacing.md),
          IntegrationMessage(_message!, isError: _isError),
        ],
        if (live) ...[const SizedBox(height: AppSpacing.lg), _picker()],
        if (!live) ...[
          const SizedBox(height: AppSpacing.lg),
          FilledButton.icon(
            onPressed: _busy ? null : () => _run(() => _connectWith(null)),
            icon: const Icon(Symbols.link, size: 20),
            label: const Text('Use the Kairon demo workspace'),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Pages the Kairon team shared for trying the import. Everyone using the demo sees the same pages.',
            style: AppTypography.bodySm.copyWith(color: AppColors.textTertiary),
          ),
          const OrDivider(),
          KeyConnectForm(
            label: 'Your own integration token',
            hint: 'ntn_…',
            helper:
                'notion.so/my-integrations → New integration → copy the Internal Integration Secret, '
                'then share pages with it from each page’s ••• → Connections.',
            buttonLabel: 'Connect with token',
            busy: _busy,
            onConnect: (token) => _run(() => _connectWith(token)),
          ),
        ],
        if (live || item.needsReauth) ...[
          const SizedBox(height: AppSpacing.xs),
          TextButton(
            onPressed: _busy
                ? null
                : () => _run(() async {
                    final nav = Navigator.of(context);
                    await ref.read(integrationsProvider.notifier).disconnectNotion();
                    nav.pop();
                    return null;
                  }),
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: const Text('Disconnect'),
          ),
        ],
      ],
    );
  }

  Widget _picker() => FutureBuilder<List<NotionItem>>(
    future: _items,
    builder: (context, snap) {
      if (snap.hasError) {
        final err = snap.error;
        return FormErrorText(err is ApiException ? err.message : 'Couldn’t load your Notion pages.');
      }
      if (!snap.hasData) return const Center(child: CircularProgressIndicator());
      final all = snap.data!;
      final goals = (ref.watch(goalsProvider).value ?? const <GoalItem>[])
          .where((g) => g.status == GoalStatus.active)
          .toList();
      final wantsTasks = all.any((i) => i.kind == 'database' && _selected.contains(i.id));
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const FieldLabel('Shared with Kairon'),
          if (all.isEmpty)
            Text(
              'Nothing shared yet. Reconnect and pick pages in Notion.',
              style: AppTypography.bodyMd.copyWith(color: AppColors.textSecondary),
            )
          else
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                for (final i in all)
                  SheetChoiceChip(
                    label: switch ((i.kind, i.imported)) {
                      ('database', _) => '${i.title} · tasks',
                      (_, true) => '${i.title} · imported',
                      _ => i.title,
                    },
                    selected: _selected.contains(i.id),
                    onTap: () =>
                        setState(() => _selected.contains(i.id) ? _selected.remove(i.id) : _selected.add(i.id)),
                  ),
              ],
            ),
          if (wantsTasks && goals.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.lg),
            const FieldLabel('Add tasks to goal (optional)'),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                for (final g in goals)
                  SheetChoiceChip(
                    label: g.shortTitle,
                    selected: _goalId == g.id,
                    onTap: () => setState(() => _goalId = _goalId == g.id ? null : g.id),
                  ),
              ],
            ),
          ],
          const SizedBox(height: AppSpacing.lg),
          SheetSubmitButton(
            label: 'Import selected',
            busy: _busy,
            onPressed: _selected.isEmpty || _selected.length > 50 ? null : () => _run(() => _import(all)),
          ),
        ],
      );
    },
  );
}
