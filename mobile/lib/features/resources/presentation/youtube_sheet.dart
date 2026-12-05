import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/networking/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../shared/widgets/kairon_sheet.dart';
import '../../goals/data/goals_repository.dart';
import '../../settings/data/integrations_repository.dart';

/// Find a YouTube video or playlist and save it as a resource (planning.md §34). Watch progress stays yours to log.
Future<void> showYouTubeSheet(BuildContext context, {String? goalId}) => showKaironSheet<void>(
  context,
  title: 'Find on YouTube',
  intro: goalId == null ? 'Saved videos land in Resources.' : 'Saved videos are linked to this goal.',
  builder: (_) => _YouTubeSearch(goalId: goalId),
);

class _YouTubeSearch extends ConsumerStatefulWidget {
  const _YouTubeSearch({this.goalId});
  final String? goalId;

  @override
  ConsumerState<_YouTubeSearch> createState() => _YouTubeSearchState();
}

class _YouTubeSearchState extends ConsumerState<_YouTubeSearch> {
  final _query = TextEditingController();
  List<YouTubeResult>? _results;
  final _saved = <String>{}; // urls saved in this sheet
  String? _saving;
  bool _searching = false;
  String? _error;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final q = _query.text.trim();
    if (q.length < 2 || _searching) return;
    setState(() {
      _searching = true;
      _error = null;
    });
    try {
      final results = await ref.read(integrationsRepositoryProvider).searchYouTube(q);
      if (mounted) setState(() => _results = results);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  Future<void> _save(YouTubeResult r) async {
    setState(() {
      _saving = r.url;
      _error = null;
    });
    try {
      await ref.read(integrationsRepositoryProvider).saveYouTube(r.url, goalId: widget.goalId);
      ref.invalidate(goalsProvider);
      if (mounted) setState(() => _saved.add(r.url));
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _saving = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final results = _results;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _query,
          autofocus: true,
          maxLength: 200,
          textInputAction: TextInputAction.search,
          onSubmitted: (_) => _search(),
          decoration: InputDecoration(
            hintText: 'e.g. Dijkstra’s algorithm',
            counterText: '',
            suffixIcon: IconButton(
              tooltip: 'Search',
              onPressed: _searching ? null : _search,
              icon: const Icon(Symbols.search),
            ),
          ),
        ),
        if (_error != null) ...[const SizedBox(height: AppSpacing.md), FormErrorText(_error!)],
        const SizedBox(height: AppSpacing.md),
        if (_searching)
          const Center(child: CircularProgressIndicator())
        else if (results != null && results.isEmpty)
          Text(
            'No videos found. Try other words.',
            style: AppTypography.bodyMd.copyWith(color: AppColors.textSecondary),
          )
        else if (results != null)
          for (final r in results)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(r.kind == 'playlist' ? Symbols.playlist_play : Symbols.smart_display),
              title: Text(r.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTypography.labelLg),
              subtitle: Text(r.detail, style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary)),
              trailing: r.savedResourceId != null || _saved.contains(r.url)
                  ? Text('Saved', style: AppTypography.labelMd.copyWith(color: AppColors.textSecondary))
                  : TextButton(
                      onPressed: _saving == null ? () => _save(r) : null,
                      child: Text(_saving == r.url ? 'Saving…' : 'Save'),
                    ),
            ),
      ],
    );
  }
}
