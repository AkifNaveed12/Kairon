import 'dart:async';
import 'dart:math';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../features/auth/data/auth_repository.dart';
import '../networking/api_client.dart';
import '../storage/offline_store.dart';

/// Current authenticated user id for isolating user-scoped offline caches and outbox rows.
final currentUserIdProvider = Provider<String?>((ref) => ref.watch(authControllerProvider)?.id);

@immutable
class SyncState {
  const SyncState({
    this.isOffline = false,
    this.isSyncing = false,
    this.lastSyncedAt,
    this.pendingCount = 0,
    this.failedCount = 0,
    this.conflictMessage,
    this.syncRevision = 0,
  });

  final bool isOffline;
  final bool isSyncing;
  final DateTime? lastSyncedAt;
  final int pendingCount;
  final int failedCount;
  final String? conflictMessage;
  final int syncRevision;

  bool get hasBanner => isOffline || isSyncing || pendingCount > 0 || failedCount > 0 || conflictMessage != null;

  String lastSyncedLabel([DateTime? now]) {
    final ts = lastSyncedAt;
    if (ts == null) return 'not synced yet';
    final diff = (now ?? DateTime.now()).difference(ts);
    if (diff.inSeconds < 45) return 'just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return DateFormat('MMM d, HH:mm').format(ts);
  }

  String bannerTitle([DateTime? now]) {
    if (conflictMessage != null) return 'Sync conflict';
    if (isSyncing) return 'Syncing ${pendingCount > 0 ? '$pendingCount ' : ''}changes…';
    if (isOffline) {
      final base = 'Offline · Last synced ${lastSyncedLabel(now)}';
      return pendingCount > 0 ? '$base · $pendingCount queued' : base;
    }
    if (failedCount > 0) return '$failedCount offline change${failedCount == 1 ? '' : 's'} need retry';
    return '$pendingCount change${pendingCount == 1 ? '' : 's'} waiting to sync';
  }

  SyncState copyWith({
    bool? isOffline,
    bool? isSyncing,
    DateTime? lastSyncedAt,
    int? pendingCount,
    int? failedCount,
    String? conflictMessage,
    bool clearConflict = false,
    int? syncRevision,
  }) => SyncState(
    isOffline: isOffline ?? this.isOffline,
    isSyncing: isSyncing ?? this.isSyncing,
    lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
    pendingCount: pendingCount ?? this.pendingCount,
    failedCount: failedCount ?? this.failedCount,
    conflictMessage: clearConflict ? null : (conflictMessage ?? this.conflictMessage),
    syncRevision: syncRevision ?? this.syncRevision,
  );
}

final syncControllerProvider = NotifierProvider<SyncController, SyncState>(SyncController.new);

class SyncController extends Notifier<SyncState> {
  static const int maxAttempts = 5;
  static final _rand = Random.secure();

  bool _flushScheduled = false;

  OfflineStore get _store => ref.read(offlineStoreProvider);
  Dio get _api => ref.read(apiClientProvider);
  String? get _userId => ref.read(currentUserIdProvider);

  @override
  SyncState build() {
    final userId = ref.watch(currentUserIdProvider);
    Future<void>.microtask(() => _hydrate(userId));
    return const SyncState();
  }

  Future<void> _hydrate(String? userId) async {
    if (userId == null) {
      state = const SyncState();
      return;
    }
    final last = await _store.lastSyncedAt(userId);
    final mutations = await _store.listMutations(userId);
    if (!ref.mounted) return;
    state = state.copyWith(
      lastSyncedAt: last,
      pendingCount: mutations.where((m) => m.status == MutationStatus.queued).length,
      failedCount: mutations.where((m) => m.status == MutationStatus.failed).length,
    );
  }

  Future<CachedEntry?> readCache(String key) async {
    final userId = _userId;
    if (userId == null) return null;
    return _store.readCache(userId, key);
  }

  Future<void> writeCache(
    String key,
    Map<String, dynamic> payload, {
    DateTime? serverSyncedAt,
    bool markOnline = true,
  }) async {
    final userId = _userId;
    if (userId == null) return;
    await _store.writeCache(userId, key, payload, serverSyncedAt: serverSyncedAt);
    if (markOnline && ref.mounted) {
      final ts = (serverSyncedAt ?? DateTime.now()).toLocal();
      state = state.copyWith(isOffline: false, lastSyncedAt: ts);
    }
  }

  void recordOnlineSuccess({DateTime? serverSyncedAt}) {
    if (!ref.mounted) return;
    state = state.copyWith(
      isOffline: false,
      lastSyncedAt: (serverSyncedAt ?? state.lastSyncedAt ?? DateTime.now()).toLocal(),
    );
    if (state.pendingCount > 0 && !state.isSyncing && !_flushScheduled) {
      _flushScheduled = true;
      Future<void>.microtask(() async {
        _flushScheduled = false;
        await flush();
      });
    }
  }

  void recordNetworkFailure() {
    if (!ref.mounted) return;
    state = state.copyWith(isOffline: true);
  }

  Future<void> enqueue({
    required String operation,
    required String method,
    required String path,
    required Map<String, dynamic> body,
    int? entityVersion,
    int? planningVersion,
    DateTime? now,
  }) async {
    final userId = _userId;
    if (userId == null) return;
    final ts = (now ?? DateTime.now()).toUtc();
    final key = 'off-${ts.microsecondsSinceEpoch}-${_rand.nextInt(1 << 24).toRadixString(16)}';
    final mutation = PendingMutation(
      id: key,
      userId: userId,
      operation: operation,
      method: method,
      path: path,
      body: body,
      entityVersion: entityVersion,
      planningVersion: planningVersion,
      idempotencyKey: key,
      createdAt: ts,
    );
    await _store.upsertMutation(mutation);
    await _refreshCounts(userId);
    if (ref.mounted) state = state.copyWith(isOffline: true);
  }

  Future<void> _refreshCounts(String userId) async {
    final all = await _store.listMutations(userId);
    if (!ref.mounted) return;
    state = state.copyWith(
      pendingCount: all.where((m) => m.status == MutationStatus.queued).length,
      failedCount: all.where((m) => m.status == MutationStatus.failed).length,
    );
  }

  /// Flushes queued offline writes in FIFO order with bounded exponential backoff & server-authoritative conflict handling.
  Future<void> flush({bool forceRetryFailed = false, DateTime? now}) async {
    final userId = _userId;
    if (userId == null || state.isSyncing) return;

    final queue = await _store.listMutations(userId);
    if (queue.isEmpty) {
      if (ref.mounted) state = state.copyWith(isOffline: false);
      return;
    }

    final clock = (now ?? DateTime.now()).toUtc();
    if (ref.mounted) state = state.copyWith(isSyncing: true);
    var syncedAny = false;
    var reconciled = false;

    try {
      for (final item in queue) {
        if (item.status == MutationStatus.failed && !forceRetryFailed) continue;
        if (!forceRetryFailed && item.nextRetryAt != null && clock.isBefore(item.nextRetryAt!)) {
          continue;
        }
        try {
          await _api.request<dynamic>(
            item.path,
            data: item.body,
            options: Options(
              method: item.method,
              headers: {
                'Idempotency-Key': item.idempotencyKey,
                if (item.entityVersion != null) 'If-Match': '"${item.entityVersion}"',
              },
            ),
          );
          await _store.removeMutation(userId, item.id);
          syncedAny = true;
          reconciled = true;
        } on DioException catch (e) {
          if (isNetworkDioError(e)) {
            final attempts = item.attemptCount + 1;
            final permanent = attempts >= maxAttempts;
            final delay = Duration(seconds: 2 << min(attempts - 1, 4));
            await _store.upsertMutation(
              item.copyWith(
                attemptCount: attempts,
                status: permanent ? MutationStatus.failed : MutationStatus.queued,
                nextRetryAt: permanent ? null : clock.add(delay),
                lastError: permanent
                    ? 'Could not sync after $maxAttempts attempts.'
                    : 'Waiting for connection.',
              ),
            );
            if (ref.mounted) state = state.copyWith(isOffline: true);
            break; // Preserve FIFO ordering on offline break.
          }

          final apiErr = ApiException.fromDio(e);
          final code = e.response?.statusCode ?? 0;
          if (code == 409) {
            // Doc 18 §21-24: server is authoritative on invalid transitions / non-mergeable conflicts.
            await _store.removeMutation(userId, item.id);
            reconciled = true;
            if (ref.mounted) state = state.copyWith(conflictMessage: apiErr.message);
          } else {
            await _store.upsertMutation(
              item.copyWith(
                attemptCount: item.attemptCount + 1,
                status: MutationStatus.failed,
                lastError: apiErr.message,
              ),
            );
          }
        }
      }
    } finally {
      await _refreshCounts(userId);
      if (ref.mounted) {
        state = state.copyWith(
          isSyncing: false,
          lastSyncedAt: syncedAny ? DateTime.now() : state.lastSyncedAt,
          isOffline: syncedAny ? false : state.isOffline,
          syncRevision: reconciled ? state.syncRevision + 1 : state.syncRevision,
        );
      }
    }
  }

  void dismissConflict() {
    if (ref.mounted) state = state.copyWith(clearConflict: true);
  }

  Future<void> clearAll() async {
    await _store.clearAll();
    if (ref.mounted) state = const SyncState();
  }
}
