import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'offline_store_stub.dart' if (dart.library.io) 'offline_store_io.dart';

@immutable
class CachedEntry {
  const CachedEntry({
    required this.key,
    required this.payload,
    required this.updatedAt,
    this.serverSyncedAt,
  });

  final String key;
  final Map<String, dynamic> payload;
  final DateTime updatedAt;
  final DateTime? serverSyncedAt;
}

enum MutationStatus { queued, failed }

@immutable
class PendingMutation {
  const PendingMutation({
    required this.id,
    required this.userId,
    required this.operation,
    required this.method,
    required this.path,
    required this.body,
    required this.idempotencyKey,
    required this.createdAt,
    this.entityVersion,
    this.planningVersion,
    this.status = MutationStatus.queued,
    this.attemptCount = 0,
    this.nextRetryAt,
    this.lastError,
  });

  factory PendingMutation.fromJson(Map<String, dynamic> json) => PendingMutation(
    id: json['id'] as String,
    userId: json['user_id'] as String,
    operation: json['operation'] as String,
    method: json['method'] as String,
    path: json['path'] as String,
    body: Map<String, dynamic>.from((json['body'] as Map?) ?? const {}),
    entityVersion: json['entity_version'] as int?,
    planningVersion: json['planning_version'] as int?,
    idempotencyKey: json['idempotency_key'] as String,
    status: (json['status'] as String?) == 'failed' ? MutationStatus.failed : MutationStatus.queued,
    attemptCount: (json['attempt_count'] as num?)?.toInt() ?? 0,
    nextRetryAt: json['next_retry_at'] != null ? DateTime.parse(json['next_retry_at'] as String) : null,
    lastError: json['last_error'] as String?,
    createdAt: DateTime.parse(json['created_at'] as String),
  );

  final String id;
  final String userId;
  final String operation;
  final String method;
  final String path;
  final Map<String, dynamic> body;
  final int? entityVersion;
  final int? planningVersion;
  final String idempotencyKey;
  final MutationStatus status;
  final int attemptCount;
  final DateTime? nextRetryAt;
  final String? lastError;
  final DateTime createdAt;

  PendingMutation copyWith({
    MutationStatus? status,
    int? attemptCount,
    DateTime? nextRetryAt,
    bool clearNextRetry = false,
    String? lastError,
  }) => PendingMutation(
    id: id,
    userId: userId,
    operation: operation,
    method: method,
    path: path,
    body: body,
    entityVersion: entityVersion,
    planningVersion: planningVersion,
    idempotencyKey: idempotencyKey,
    createdAt: createdAt,
    status: status ?? this.status,
    attemptCount: attemptCount ?? this.attemptCount,
    nextRetryAt: clearNextRetry ? null : (nextRetryAt ?? this.nextRetryAt),
    lastError: lastError ?? this.lastError,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'user_id': userId,
    'operation': operation,
    'method': method,
    'path': path,
    'body': body,
    'entity_version': entityVersion,
    'planning_version': planningVersion,
    'idempotency_key': idempotencyKey,
    'status': status.name,
    'attempt_count': attemptCount,
    'next_retry_at': nextRetryAt?.toUtc().toIso8601String(),
    'last_error': lastError,
    'created_at': createdAt.toUtc().toIso8601String(),
  };
}

/// Non-secret, user-scoped local persistence (SQLite on Android/iOS/macOS, SharedPreferences on Web).
abstract interface class OfflineStore {
  Future<CachedEntry?> readCache(String userId, String key);
  Future<void> writeCache(String userId, String key, Map<String, dynamic> payload, {DateTime? serverSyncedAt});
  Future<DateTime?> lastSyncedAt(String userId);
  Future<List<PendingMutation>> listMutations(String userId);
  Future<void> upsertMutation(PendingMutation mutation);
  Future<void> removeMutation(String userId, String id);
  Future<void> clearAll();
}

final offlineStoreProvider = Provider<OfflineStore>((_) => createPlatformOfflineStore());

OfflineStore createPlatformOfflineStore() => createIoSqliteStore() ?? PrefsOfflineStore();

/// SharedPreferences implementation used on Web / fallback desktop platforms.
class PrefsOfflineStore implements OfflineStore {
  static const _cachePrefix = 'kairon.offline.cache.';
  static const _queuePrefix = 'kairon.offline.queue.';
  static const _syncPrefix = 'kairon.offline.sync.';

  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  @override
  Future<CachedEntry?> readCache(String userId, String key) async {
    final raw = (await _prefs).getString('$_cachePrefix$userId::$key');
    if (raw == null) return null;
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    return CachedEntry(
      key: key,
      payload: Map<String, dynamic>.from(decoded['payload'] as Map),
      updatedAt: DateTime.parse(decoded['updated_at'] as String),
      serverSyncedAt: decoded['server_synced_at'] != null ? DateTime.parse(decoded['server_synced_at'] as String) : null,
    );
  }

  @override
  Future<void> writeCache(String userId, String key, Map<String, dynamic> payload, {DateTime? serverSyncedAt}) async {
    final prefs = await _prefs;
    final now = DateTime.now().toUtc();
    await prefs.setString(
      '$_cachePrefix$userId::$key',
      jsonEncode({
        'payload': payload,
        'updated_at': now.toIso8601String(),
        'server_synced_at': serverSyncedAt?.toUtc().toIso8601String(),
      }),
    );
    await prefs.setString('$_syncPrefix$userId', (serverSyncedAt ?? now).toUtc().toIso8601String());
  }

  @override
  Future<DateTime?> lastSyncedAt(String userId) async {
    final raw = (await _prefs).getString('$_syncPrefix$userId');
    return raw != null ? DateTime.parse(raw).toLocal() : null;
  }

  @override
  Future<List<PendingMutation>> listMutations(String userId) async {
    final raw = (await _prefs).getString('$_queuePrefix$userId');
    if (raw == null) return const [];
    final items = (jsonDecode(raw) as List).cast<Map<String, dynamic>>();
    return [for (final item in items) PendingMutation.fromJson(item)]
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
  }

  @override
  Future<void> upsertMutation(PendingMutation mutation) async {
    final list = [...await listMutations(mutation.userId)];
    final idx = list.indexWhere((m) => m.id == mutation.id);
    if (idx >= 0) {
      list[idx] = mutation;
    } else {
      list.add(mutation);
    }
    await (await _prefs).setString('$_queuePrefix${mutation.userId}', jsonEncode([for (final m in list) m.toJson()]));
  }

  @override
  Future<void> removeMutation(String userId, String id) async {
    final list = [...await listMutations(userId)]..removeWhere((m) => m.id == id);
    await (await _prefs).setString('$_queuePrefix$userId', jsonEncode([for (final m in list) m.toJson()]));
  }

  @override
  Future<void> clearAll() async {
    final prefs = await _prefs;
    for (final k in prefs.getKeys().toList()) {
      if (k.startsWith(_cachePrefix) || k.startsWith(_queuePrefix) || k.startsWith(_syncPrefix)) {
        await prefs.remove(k);
      }
    }
  }
}

/// Fast in-memory store used in widget & unit tests without touching disk or platform channels.
class MemoryOfflineStore implements OfflineStore {
  final Map<String, CachedEntry> _cache = {};
  final Map<String, DateTime> _lastSynced = {};
  final List<PendingMutation> _queue = [];

  @override
  Future<CachedEntry?> readCache(String userId, String key) async => _cache['$userId::$key'];

  @override
  Future<void> writeCache(String userId, String key, Map<String, dynamic> payload, {DateTime? serverSyncedAt}) async {
    final now = DateTime.now().toUtc();
    _cache['$userId::$key'] = CachedEntry(
      key: key,
      payload: Map<String, dynamic>.from(payload),
      updatedAt: now,
      serverSyncedAt: serverSyncedAt?.toUtc(),
    );
    _lastSynced[userId] = (serverSyncedAt ?? now).toLocal();
  }

  @override
  Future<DateTime?> lastSyncedAt(String userId) async => _lastSynced[userId];

  @override
  Future<List<PendingMutation>> listMutations(String userId) async {
    final list = _queue.where((m) => m.userId == userId).toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return list;
  }

  @override
  Future<void> upsertMutation(PendingMutation mutation) async {
    final idx = _queue.indexWhere((m) => m.id == mutation.id && m.userId == mutation.userId);
    if (idx >= 0) {
      _queue[idx] = mutation;
    } else {
      _queue.add(mutation);
    }
  }

  @override
  Future<void> removeMutation(String userId, String id) async {
    _queue.removeWhere((m) => m.userId == userId && m.id == id);
  }

  @override
  Future<void> clearAll() async {
    _cache.clear();
    _lastSynced.clear();
    _queue.clear();
  }
}
