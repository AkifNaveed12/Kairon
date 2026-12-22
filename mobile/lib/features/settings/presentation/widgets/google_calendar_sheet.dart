import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/networking/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../shared/widgets/or_divider.dart';
import '../../data/integrations_repository.dart';
import 'integration_status_card.dart';
import 'key_connect_form.dart';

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

  Future<void> _connectIcal(String url) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = null;
      _isError = false;
    });
    try {
      final res = await ref.read(integrationsProvider.notifier).connectGoogleIcal(url);
      if (!mounted) return;
      setState(() {
        _busy = false;
        _message = 'Connected read-only · ${res.created} events imported. Tap Sync now after calendar changes.';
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

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        MediaQuery.viewInsetsOf(context).bottom + AppSpacing.lg,
      ),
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
          IntegrationStatusCard(item: item, icon: Symbols.calendar_month),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Optional. Imports busy calendar commitments into Kairon while keeping PostgreSQL as the source of truth for your schedule.',
            style: AppTypography.bodyMd.copyWith(color: AppColors.textSecondary),
          ),
          if (_message != null) ...[
            const SizedBox(height: AppSpacing.md),
            IntegrationMessage(_message!, isError: _isError),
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
            const OrDivider(),
            KeyConnectForm(
              label: 'Secret address in iCal format',
              hint: 'https://calendar.google.com/calendar/ical/…/basic.ics',
              helper:
                  'Google Calendar on the web → Settings → your calendar → Integrate calendar. '
                  'Read-only: Kairon sees your busy times but never writes to Google.',
              buttonLabel: 'Connect with link',
              secret: false,
              busy: _busy,
              onConnect: _connectIcal,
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
