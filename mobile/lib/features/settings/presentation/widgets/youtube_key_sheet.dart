import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/networking/api_client.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/kairon_sheet.dart';
import '../../data/integrations_repository.dart';
import 'integration_status_card.dart';
import 'key_connect_form.dart';

/// Optional: search and save YouTube with the user's own quota instead of the shared server key.
Future<void> showYouTubeKeySheet(BuildContext context) => showKaironSheet<void>(
  context,
  title: 'Your YouTube API key',
  intro: 'Kairon has a shared key that works out of the box. Add your own if searches start hitting the daily limit.',
  builder: (_) => const _YouTubeKeyBody(),
);

class _YouTubeKeyBody extends ConsumerStatefulWidget {
  const _YouTubeKeyBody();

  @override
  ConsumerState<_YouTubeKeyBody> createState() => _YouTubeKeyBodyState();
}

class _YouTubeKeyBodyState extends ConsumerState<_YouTubeKeyBody> {
  bool _busy = false;
  String? _message;
  bool _isError = false;

  Future<void> _connect(String key) async {
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await ref.read(integrationsProvider.notifier).connectWithToken('youtube', key);
      if (!mounted) return;
      setState(() {
        _message = 'Saved. YouTube searches now use your key.';
        _isError = false;
      });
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

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (_message != null) ...[
        IntegrationMessage(_message!, isError: _isError),
        const SizedBox(height: AppSpacing.md),
      ],
      KeyConnectForm(
        label: 'API key',
        hint: 'AIza…',
        helper: 'console.cloud.google.com → APIs & Services → enable YouTube Data API v3 → Credentials → API key.',
        buttonLabel: 'Save key',
        primary: true,
        busy: _busy,
        onConnect: _connect,
      ),
    ],
  );
}
