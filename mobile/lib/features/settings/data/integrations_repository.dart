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

abstract interface class IntegrationsRepository {
  Future<List<IntegrationStatusItem>> fetchIntegrations();
  Future<String> connectGoogleCalendar();
  Future<GoogleSyncSummary> syncGoogleCalendar();
  Future<void> disconnectGoogleCalendar();
}

final integrationsRepositoryProvider = Provider<IntegrationsRepository>(
  (ref) => ApiIntegrationsRepository(ref.watch(apiClientProvider)),
);

final integrationsProvider = AsyncNotifierProvider<IntegrationsNotifier, List<IntegrationStatusItem>>(
  IntegrationsNotifier.new,
);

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

  Future<T> _guard<T>(Future<T> Function() fn) async {
    try {
      return await fn();
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }
}
