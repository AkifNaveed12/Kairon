import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/networking/api_client.dart';
import '../../plan/data/plan_repository.dart';
import '../../schedule/data/calendar_repository.dart';

typedef ExternalUrlLauncher = Future<bool> Function(Uri uri);

final externalUrlLauncherProvider = Provider<ExternalUrlLauncher>(
  (_) => (uri) => launchUrl(uri, mode: LaunchMode.externalApplication),
);

@immutable
class IntegrationStatusItem {
  const IntegrationStatusItem({
    required this.provider,
    required this.status,
    this.externalAccountId,
    this.lastSyncedAt,
    this.lastError,
  });

  factory IntegrationStatusItem.fromJson(Map<String, dynamic> json) => IntegrationStatusItem(
    provider: json['provider'] as String,
    status: json['status'] as String? ?? 'disconnected',
    externalAccountId: json['external_account_id'] as String?,
    lastSyncedAt: json['last_synced_at'] == null ? null : DateTime.tryParse(json['last_synced_at'] as String),
    lastError: json['last_error'] as String?,
  );

  final String provider;
  final String status;
  final String? externalAccountId;
  final DateTime? lastSyncedAt;
  final String? lastError;

  bool get isConnected => status == 'connected' || status == 'syncing';
  bool get needsReauth => status == 'reauthorization_required';
  bool get hasError => status == 'error';

  String get statusLabel => switch (status) {
    'connected' => lastSyncedAt == null
        ? 'Connected'
        : 'Connected · ${DateFormat.MMMd().add_Hm().format(lastSyncedAt!.toLocal())}',
    'syncing' => 'Syncing…',
    'pending' => 'Finish browser authorization',
    'error' => 'Sync error',
    'reauthorization_required' => 'Needs reconnect',
    _ => 'Not connected',
  };
}

@immutable
class GoogleSyncSummary {
  const GoogleSyncSummary({
    required this.status,
    this.created = 0,
    this.updated = 0,
    this.deleted = 0,
    this.exported = 0,
  });

  factory GoogleSyncSummary.fromJson(Map<String, dynamic> json) => GoogleSyncSummary(
    status: json['status'] as String? ?? 'completed',
    created: (json['created'] as num?)?.toInt() ?? 0,
    updated: (json['updated'] as num?)?.toInt() ?? 0,
    deleted: (json['deleted'] as num?)?.toInt() ?? 0,
    exported: (json['exported'] as num?)?.toInt() ?? 0,
  );

  final String status;
  final int created;
  final int updated;
  final int deleted;
  final int exported;
}

@immutable
class GitHubSyncSummary {
  const GitHubSyncSummary({required this.status, this.imported = 0, this.missingRepos = const []});

  factory GitHubSyncSummary.fromJson(Map<String, dynamic> json) => GitHubSyncSummary(
    status: json['status'] as String? ?? 'completed',
    imported: (json['imported'] as num?)?.toInt() ?? 0,
    missingRepos: (json['missing_repos'] as List? ?? const []).cast<String>(),
  );

  final String status;
  final int imported;
  final List<String> missingRepos;
}

typedef GitHubRepoLink = ({String goalId, String repo});

@immutable
class GitHubCommitItem {
  const GitHubCommitItem({required this.repo, required this.message, required this.occurredAt, this.url});

  factory GitHubCommitItem.fromJson(Map<String, dynamic> json) => GitHubCommitItem(
    repo: json['repo'] as String,
    message: json['message'] as String,
    occurredAt: DateTime.parse(json['occurred_at'] as String),
    url: json['url'] as String?,
  );

  final String repo;
  final String message;
  final DateTime occurredAt;
  final String? url;
}

/// Commits are evidence of activity, never proof of learning (planning.md §31).
@immutable
class GitHubActivity {
  const GitHubActivity({required this.commitCount, required this.repos, required this.recent});

  factory GitHubActivity.fromJson(Map<String, dynamic> json) => GitHubActivity(
    commitCount: (json['commit_count'] as num).toInt(),
    repos: (json['repos'] as List).cast<String>(),
    recent: [for (final c in (json['recent'] as List).cast<Map<String, dynamic>>()) GitHubCommitItem.fromJson(c)],
  );

  final int commitCount;
  final List<String> repos;
  final List<GitHubCommitItem> recent;
}

@immutable
class NotionItem {
  const NotionItem({required this.id, required this.kind, required this.title, this.imported = false});

  factory NotionItem.fromJson(Map<String, dynamic> json) => NotionItem(
    id: json['id'] as String,
    kind: json['kind'] as String,
    title: json['title'] as String,
    imported: json['imported'] as bool? ?? false,
  );

  final String id;

  /// `page` (imported as a resource) or `database` (rows imported as tasks).
  final String kind;
  final String title;
  final bool imported;
}

@immutable
class NotionImportSummary {
  const NotionImportSummary({
    required this.status,
    this.created = 0,
    this.updated = 0,
    this.unchanged = 0,
    this.missing = 0,
  });

  factory NotionImportSummary.fromJson(Map<String, dynamic> json) => NotionImportSummary(
    status: json['status'] as String? ?? 'completed',
    created: (json['created'] as num?)?.toInt() ?? 0,
    updated: (json['updated'] as num?)?.toInt() ?? 0,
    unchanged: (json['unchanged'] as num?)?.toInt() ?? 0,
    missing: (json['missing'] as List?)?.length ?? 0,
  );

  final String status;
  final int created;
  final int updated;
  final int unchanged;
  final int missing;
}

@immutable
class YouTubeResult {
  const YouTubeResult({
    required this.kind,
    required this.title,
    required this.channel,
    required this.url,
    this.durationSeconds,
    this.itemCount,
    this.savedResourceId,
  });

  factory YouTubeResult.fromJson(Map<String, dynamic> json) => YouTubeResult(
    kind: json['kind'] as String,
    title: json['title'] as String,
    channel: json['channel'] as String? ?? '',
    url: json['url'] as String,
    durationSeconds: (json['duration_seconds'] as num?)?.toInt(),
    itemCount: (json['item_count'] as num?)?.toInt(),
    savedResourceId: json['saved_resource_id'] as String?,
  );

  /// `video` or `playlist`.
  final String kind;
  final String title;
  final String channel;
  final String url;
  final int? durationSeconds;
  final int? itemCount;
  final String? savedResourceId;

  String get detail {
    final size = switch ((durationSeconds, itemCount)) {
      (final s?, _) when s >= 3600 => '${s ~/ 3600} h ${(s % 3600) ~/ 60} min',
      (final s?, _) => '${(s / 60).ceil()} min',
      (_, final n?) => '$n ${n == 1 ? 'video' : 'videos'}',
      _ => kind == 'playlist' ? 'Playlist' : 'Video',
    };
    return channel.isEmpty ? size : '$channel · $size';
  }
}

abstract interface class IntegrationsRepository {
  Future<List<IntegrationStatusItem>> fetchIntegrations();
  Future<String> connectGoogleCalendar();
  Future<GoogleSyncSummary> syncGoogleCalendar();
  Future<void> disconnectGoogleCalendar();
  Future<String> connectGitHub();
  Future<GitHubSyncSummary> syncGitHub();
  Future<List<String>> fetchGitHubRepos();
  Future<List<GitHubRepoLink>> fetchGitHubLinks();
  Future<List<GitHubRepoLink>> setGitHubLinks(String goalId, List<String> repos);
  Future<GitHubActivity> fetchGitHubActivity({required DateTime since});
  Future<void> disconnectGitHub();
  Future<String> connectNotion();
  Future<List<NotionItem>> fetchNotionItems();
  Future<NotionImportSummary> importNotion(List<NotionItem> items, {String? goalId});
  Future<void> disconnectNotion();
  Future<List<YouTubeResult>> searchYouTube(String query);

  /// Connects with a pasted key (Notion token, GitHub personal access token, YouTube API key). A null Notion
  /// token connects the shared Kairon demo workspace.
  Future<void> connectWithToken(String provider, String? token);

  /// Read-only Google Calendar from its "Secret address in iCal format"; imports right away.
  Future<GoogleSyncSummary> connectGoogleIcal(String url);

  /// Saves a YouTube video/playlist as a resource; returns its id. Saving the same one twice returns the same id.
  Future<String> saveYouTube(String url, {String? goalId});
}

final integrationsRepositoryProvider = Provider<IntegrationsRepository>(
  (ref) => ApiIntegrationsRepository(ref.watch(apiClientProvider)),
);

final integrationsProvider = AsyncNotifierProvider<IntegrationsNotifier, List<IntegrationStatusItem>>(
  IntegrationsNotifier.new,
);

final githubLinksProvider = FutureProvider<List<GitHubRepoLink>>(
  (ref) => ref.watch(integrationsRepositoryProvider).fetchGitHubLinks(),
);

/// Commit evidence since [since]; null when GitHub isn't connected so callers can offer to connect.
final githubActivityProvider = FutureProvider.family<GitHubActivity?, DateTime>((ref, since) async {
  final items = await ref.watch(integrationsProvider.future);
  final github = items.where((i) => i.provider == 'github').firstOrNull;
  if (github == null || github.status == 'disconnected' || github.status == 'pending') return null;
  return ref.watch(integrationsRepositoryProvider).fetchGitHubActivity(since: since);
});

class IntegrationsNotifier extends AsyncNotifier<List<IntegrationStatusItem>> {
  IntegrationsRepository get _repo => ref.read(integrationsRepositoryProvider);

  @override
  Future<List<IntegrationStatusItem>> build() => ref.watch(integrationsRepositoryProvider).fetchIntegrations();

  IntegrationStatusItem byProvider(String provider) =>
      state.value?.where((i) => i.provider == provider).firstOrNull ??
      IntegrationStatusItem(provider: provider, status: 'disconnected');

  Future<void> refresh() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() => _repo.fetchIntegrations());
  }

  Future<String> connectGoogle() async {
    final url = await _repo.connectGoogleCalendar();
    ref.invalidateSelf();
    return url;
  }

  Future<GoogleSyncSummary> syncGoogle() async {
    final res = await _repo.syncGoogleCalendar();
    ref
      ..invalidateSelf()
      ..invalidate(todayPlanProvider)
      ..invalidate(weekPlanProvider)
      ..invalidate(scheduleChangesProvider)
      ..invalidate(commitmentsProvider);
    return res;
  }

  Future<String> connectGitHub() async {
    final url = await _repo.connectGitHub();
    ref.invalidateSelf();
    return url;
  }

  Future<GitHubSyncSummary> syncGitHub() async {
    final res = await _repo.syncGitHub();
    ref
      ..invalidateSelf()
      ..invalidate(githubActivityProvider);
    return res;
  }

  Future<void> disconnectGitHub() async {
    await _repo.disconnectGitHub();
    ref
      ..invalidateSelf()
      ..invalidate(githubLinksProvider)
      ..invalidate(githubActivityProvider);
  }

  Future<String> connectNotion() async {
    final url = await _repo.connectNotion();
    ref.invalidateSelf();
    return url;
  }

  Future<void> disconnectNotion() async {
    await _repo.disconnectNotion();
    ref.invalidateSelf();
  }

  Future<void> connectWithToken(String provider, String? token) async {
    await _repo.connectWithToken(provider, token);
    ref.invalidateSelf();
    if (provider == 'github') ref.invalidate(githubActivityProvider);
  }

  Future<GoogleSyncSummary> connectGoogleIcal(String url) async {
    final res = await _repo.connectGoogleIcal(url);
    ref
      ..invalidateSelf()
      ..invalidate(todayPlanProvider)
      ..invalidate(weekPlanProvider)
      ..invalidate(scheduleChangesProvider)
      ..invalidate(commitmentsProvider);
    return res;
  }

  Future<void> disconnectGoogle() async {
    await _repo.disconnectGoogleCalendar();
    ref
      ..invalidateSelf()
      ..invalidate(todayPlanProvider)
      ..invalidate(weekPlanProvider)
      ..invalidate(scheduleChangesProvider)
      ..invalidate(commitmentsProvider);
  }
}

class ApiIntegrationsRepository implements IntegrationsRepository {
  ApiIntegrationsRepository(this._api);

  final Dio _api;

  @override
  Future<List<IntegrationStatusItem>> fetchIntegrations() => _guard(() async {
    final res = await _api.get<Map<String, dynamic>>('/integrations');
    return [
      for (final item in (res.data!['items'] as List).cast<Map<String, dynamic>>())
        IntegrationStatusItem.fromJson(item),
    ];
  });

  @override
  Future<String> connectGoogleCalendar() => _guard(() async {
    final res = await _api.post<Map<String, dynamic>>('/integrations/google-calendar/connect');
    return res.data!['authorization_url'] as String;
  });

  @override
  Future<GoogleSyncSummary> syncGoogleCalendar() => _guard(() async {
    final res = await _api.post<Map<String, dynamic>>('/integrations/google-calendar/sync', data: const {});
    return GoogleSyncSummary.fromJson(res.data!);
  });

  @override
  Future<void> disconnectGoogleCalendar() =>
      _guard(() => _api.post<void>('/integrations/google-calendar/disconnect'));

  @override
  Future<void> connectWithToken(String provider, String? token) => _guard(
    () => _api.post<void>('/integrations/$provider/token', data: {'token': ?token}),
  );

  @override
  Future<GoogleSyncSummary> connectGoogleIcal(String url) => _guard(() async {
    final res = await _api.post<Map<String, dynamic>>('/integrations/google-calendar/ical', data: {'url': url});
    return GoogleSyncSummary.fromJson(res.data!);
  });

  @override
  Future<String> connectGitHub() => _guard(() async {
    final res = await _api.post<Map<String, dynamic>>('/integrations/github/connect');
    return res.data!['authorization_url'] as String;
  });

  @override
  Future<GitHubSyncSummary> syncGitHub() => _guard(() async {
    final res = await _api.post<Map<String, dynamic>>('/integrations/github/sync');
    final result = await _awaitJob(res.data!['job_id'] as String);
    return GitHubSyncSummary.fromJson(result);
  });

  /// Integration syncs/imports run as background jobs; wait briefly so the sheet can report the outcome.
  Future<Map<String, dynamic>> _awaitJob(String jobId) async {
    for (var i = 0; i < 40; i++) {
      final job = (await _api.get<Map<String, dynamic>>('/jobs/$jobId')).data!;
      final status = job['status'] as String;
      if (status == 'succeeded') return job['result'] as Map<String, dynamic>;
      if (status == 'failed' || status == 'dead') return const {'status': 'error'};
      await Future<void>.delayed(const Duration(milliseconds: 500));
    }
    return const {'status': 'queued'};
  }

  @override
  Future<String> connectNotion() => _guard(() async {
    final res = await _api.post<Map<String, dynamic>>('/integrations/notion/connect');
    return res.data!['authorization_url'] as String;
  });

  @override
  Future<List<NotionItem>> fetchNotionItems() => _guard(() async {
    final res = await _api.get<List<dynamic>>('/integrations/notion/items');
    return [for (final r in res.data!.cast<Map<String, dynamic>>()) NotionItem.fromJson(r)];
  });

  @override
  Future<NotionImportSummary> importNotion(List<NotionItem> items, {String? goalId}) => _guard(() async {
    final res = await _api.post<Map<String, dynamic>>(
      '/integrations/notion/import',
      data: {
        'items': [for (final i in items) {'id': i.id, 'kind': i.kind}],
        'goal_id': ?goalId,
      },
    );
    return NotionImportSummary.fromJson(await _awaitJob(res.data!['job_id'] as String));
  });

  @override
  Future<List<YouTubeResult>> searchYouTube(String query) => _guard(() async {
    final res = await _api.get<List<dynamic>>('/integrations/youtube/search', queryParameters: {'q': query});
    return [for (final r in res.data!.cast<Map<String, dynamic>>()) YouTubeResult.fromJson(r)];
  });

  @override
  Future<String> saveYouTube(String url, {String? goalId}) => _guard(() async {
    final res = await _api.post<Map<String, dynamic>>(
      '/integrations/youtube/resources',
      data: {'url': url, 'goal_id': ?goalId},
    );
    return res.data!['id'] as String;
  });

  @override
  Future<void> disconnectNotion() => _guard(() => _api.post<void>('/integrations/notion/disconnect'));

  @override
  Future<List<String>> fetchGitHubRepos() => _guard(() async {
    final res = await _api.get<List<dynamic>>('/integrations/github/repos');
    return [for (final r in res.data!.cast<Map<String, dynamic>>()) r['full_name'] as String];
  });

  @override
  Future<List<GitHubRepoLink>> fetchGitHubLinks() =>
      _guard(() async => _links((await _api.get<List<dynamic>>('/integrations/github/links')).data!));

  @override
  Future<List<GitHubRepoLink>> setGitHubLinks(String goalId, List<String> repos) => _guard(() async {
    final res = await _api.put<List<dynamic>>('/integrations/github/links', data: {'goal_id': goalId, 'repos': repos});
    return _links(res.data!);
  });

  static List<GitHubRepoLink> _links(List<dynamic> rows) => [
    for (final r in rows.cast<Map<String, dynamic>>())
      (goalId: r['goal_id'] as String, repo: r['repo_full_name'] as String),
  ];

  @override
  Future<GitHubActivity> fetchGitHubActivity({required DateTime since}) => _guard(() async {
    final res = await _api.get<Map<String, dynamic>>(
      '/integrations/github/activity',
      queryParameters: {'since': since.toUtc().toIso8601String()},
    );
    return GitHubActivity.fromJson(res.data!);
  });

  @override
  Future<void> disconnectGitHub() => _guard(() => _api.post<void>('/integrations/github/disconnect'));

  Future<T> _guard<T>(Future<T> Function() fn) async {
    try {
      return await fn();
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }
}
