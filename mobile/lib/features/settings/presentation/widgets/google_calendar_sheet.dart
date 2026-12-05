import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/networking/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../data/integrations_repository.dart';

/// Opens the Google Calendar connection & sync management bottom sheet from Settings (planning.md §30).
Future<void> showGoogleCalendarSheet(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  backgroundColor: AppColors.surface,
  shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
  builder: (_) => const SafeArea(child: _GoogleCalendarSheet()),
);

class _GoogleCalendarSheet extends ConsumerStatefulWidget {
  const _GoogleCalendarSheet();

  @override
  ConsumerState<_GoogleCalendarSheet> createState() => _GoogleCalendarSheetState();
}

class _GoogleCalendarSheetState extends ConsumerState<_GoogleCalendarSheet> {
  bool _busy = false;
  String? _message;
  bool _isError = false;

  Future<void> _connect() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = null;
      _isError = false;
    });
    try {
      final url = await ref.read(integrationsProvider.notifier).connectGoogle();
      final launched = await ref.read(externalUrlLauncherProvider)(Uri.parse(url));
      if (!mounted) return;
      setState(() {
        _busy = false;
        _message = launched
            ? 'Finish authorization in your browser, then tap Refresh status.'
            : 'Open the authorization link in your browser to finish connecting.';
        _isError = !launched;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _message = e.message;
        _isError = true;
      });
    }
  }

  Future<void> _sync() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = null;
      _isError = false;
    });
    try {
      final res = await ref.read(integrationsProvider.notifier).syncGoogle();
      if (!mounted) return;
      setState(() {
        _busy = false;
        if (res.status == 'error') {
          _message = 'Google Calendar could not be reached right now. Your local schedule is unaffected.';
          _isError = true;
        } else {
          _message = 'Synced ${res.created} added · ${res.updated} updated · ${res.deleted} removed.';
          _isError = false;
        }
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _message = e.message;
        _isError = true;
      });
    }
  }

  Future<void> _disconnect() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = null;
      _isError = false;
    });
    try {
      await ref.read(integrationsProvider.notifier).disconnectGoogle();
      if (mounted) Navigator.of(context).pop();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _message = e.message;
        _isError = true;
      });
    }
  }

  Future<void> _refresh() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    await ref.read(integrationsProvider.notifier).refresh();
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final asyncList = ref.watch(integrationsProvider);
    final item =
        asyncList.value?.where((i) => i.provider == 'google_calendar').firstOrNull ??
        const IntegrationStatusItem(provider: 'google_calendar', status: 'disconnected');

    final (bgColor, fgColor) = switch (item.status) {
      'connected' || 'syncing' => (AppColors.successSubtle, AppColors.textPrimary),
      'error' || 'reauthorization_required' => (AppColors.errorSubtle, AppColors.error),
      _ => (AppColors.surfaceElevated, AppColors.textSecondary),
    };

    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.md, AppSpacing.lg, AppSpacing.lg),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text('Google Calendar', style: AppTypography.headlineSm)),
              IconButton(
                tooltip: 'Close',
                onPressed: _busy ? null : () => Navigator.of(context).pop(),
                icon: const Icon(Symbols.close),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
            decoration: BoxDecoration(color: bgColor, borderRadius: AppRadii.md),
            child: Row(
              children: [
                Icon(
                  item.isConnected ? Symbols.check_circle : Symbols.calendar_month,
                  size: 20,
                  color: fgColor,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(item.statusLabel, style: AppTypography.labelLg.copyWith(color: fgColor)),
                      if (item.externalAccountId != null)
                        Text(item.externalAccountId!, style: AppTypography.bodySm.copyWith(color: fgColor)),
                      if (item.lastError != null && (item.hasError || item.needsReauth))
                        Text(item.lastError!, style: AppTypography.bodySm.copyWith(color: AppColors.error)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Optional. Imports busy calendar commitments into Kairon while keeping PostgreSQL as the source of truth for your schedule.',
            style: AppTypography.bodyMd.copyWith(color: AppColors.textSecondary),
          ),
          if (_message != null) ...[
            const SizedBox(height: AppSpacing.md),
            Container(
              padding: const EdgeInsets.all(AppSpacing.sm),
              decoration: BoxDecoration(
                color: _isError ? AppColors.errorSubtle : AppColors.accentSubtle,
                borderRadius: AppRadii.sm,
              ),
              child: Text(
                _message!,
                style: AppTypography.bodySm.copyWith(color: _isError ? AppColors.error : AppColors.textPrimary),
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.lg),
          if (item.isConnected || item.hasError) ...[
            FilledButton.icon(
              onPressed: _busy ? null : _sync,
              icon: const Icon(Symbols.sync, size: 20),
              label: Text(_busy ? 'Syncing…' : 'Sync now'),
            ),
            const SizedBox(height: AppSpacing.xs),
          ],
          if (!item.isConnected) ...[
            FilledButton.icon(
              onPressed: _busy ? null : _connect,
              icon: const Icon(Symbols.link, size: 20),
              label: Text(item.needsReauth ? 'Reconnect Google Calendar' : 'Connect Google Calendar'),
            ),
            const SizedBox(height: AppSpacing.xs),
            OutlinedButton(
              onPressed: _busy ? null : _refresh,
              child: const Text('Refresh status'),
            ),
          ],
          if (item.isConnected || item.hasError || item.needsReauth) ...[
            const SizedBox(height: AppSpacing.xs),
            TextButton(
              onPressed: _busy ? null : _disconnect,
              style: TextButton.styleFrom(foregroundColor: AppColors.error),
              child: const Text('Disconnect'),
            ),
          ],
        ],
      ),
    );
  }
}
