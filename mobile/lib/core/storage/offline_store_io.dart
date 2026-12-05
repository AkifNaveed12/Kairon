import 'dart:convert';
import 'dart:io';

import 'package:sqflite/sqflite.dart';

import 'offline_store.dart';

OfflineStore? createIoSqliteStore() {
  if (Platform.environment.containsKey('FLUTTER_TEST')) return MemoryOfflineStore();
  return (Platform.isAndroid || Platform.isIOS || Platform.isMacOS) ? SqliteOfflineStore() : null;
}

/// SQLite-backed store (Android/iOS/macOS) keeping read cache separate from pending mutations (doc 18 §6).
class SqliteOfflineStore implements OfflineStore {
  Database? _db;

  Future<Database> _open() async {
    if (_db != null) return _db!;
    final dbPath = await getDatabasesPath();
    final fullPath = '$dbPath${Platform.pathSeparator}kairon_offline.db';
    _db = await openDatabase(
      fullPath,
      version: 1,
      onCreate: (db, _) async {
        await db.execute('''
          CREATE TABLE cache_entries (
            user_id TEXT NOT NULL,
            cache_key TEXT NOT NULL,
            payload_json TEXT NOT NULL,
            updated_at TEXT NOT NULL,
            server_synced_at TEXT,
            PRIMARY KEY (user_id, cache_key)
          )
        ''');
        await db.execute('''
          CREATE TABLE pending_mutations (
            id TEXT PRIMARY KEY,
            user_id TEXT NOT NULL,
            operation TEXT NOT NULL,
            method TEXT NOT NULL,
            path TEXT NOT NULL,
            body_json TEXT NOT NULL,
            entity_version INTEGER,
            planning_version INTEGER,
            idempotency_key TEXT NOT NULL,
            status TEXT NOT NULL,
            attempt_count INTEGER NOT NULL DEFAULT 0,
            next_retry_at TEXT,
            last_error TEXT,
            created_at TEXT NOT NULL
          )
        ''');
        await db.execute('CREATE INDEX pending_user_created_idx ON pending_mutations (user_id, created_at)');
      },
    );
    return _db!;
  }

  @override
  Future<CachedEntry?> readCache(String userId, String key) async {
    final db = await _open();
    final rows = await db.query(
      'cache_entries',
      where: 'user_id = ? AND cache_key = ?',
      whereArgs: [userId, key],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final row = rows.first;
    return CachedEntry(
      key: key,
      payload: Map<String, dynamic>.from(jsonDecode(row['payload_json'] as String) as Map),
      updatedAt: DateTime.parse(row['updated_at'] as String),
      serverSyncedAt: row['server_synced_at'] != null ? DateTime.parse(row['server_synced_at'] as String) : null,
    );
  }

  @override
  Future<void> writeCache(String userId, String key, Map<String, dynamic> payload, {DateTime? serverSyncedAt}) async {
    final db = await _open();
    final now = DateTime.now().toUtc();
    await db.insert('cache_entries', {
      'user_id': userId,
      'cache_key': key,
      'payload_json': jsonEncode(payload),
      'updated_at': now.toIso8601String(),
      'server_synced_at': (serverSyncedAt ?? now).toUtc().toIso8601String(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  @override
  Future<DateTime?> lastSyncedAt(String userId) async {
    final db = await _open();
    final rows = await db.rawQuery(
      'SELECT MAX(COALESCE(server_synced_at, updated_at)) AS ts FROM cache_entries WHERE user_id = ?',
      [userId],
    );
    final ts = rows.first['ts'] as String?;
    return ts != null ? DateTime.parse(ts).toLocal() : null;
  }

  @override
  Future<List<PendingMutation>> listMutations(String userId) async {
    final db = await _open();
    final rows = await db.query('pending_mutations', where: 'user_id = ?', whereArgs: [userId], orderBy: 'created_at');
    return [
      for (final row in rows)
        PendingMutation(
          id: row['id'] as String,
          userId: row['user_id'] as String,
          operation: row['operation'] as String,
          method: row['method'] as String,
          path: row['path'] as String,
          body: Map<String, dynamic>.from(jsonDecode(row['body_json'] as String) as Map),
          entityVersion: row['entity_version'] as int?,
          planningVersion: row['planning_version'] as int?,
          idempotencyKey: row['idempotency_key'] as String,
          status: (row['status'] as String) == 'failed' ? MutationStatus.failed : MutationStatus.queued,
          attemptCount: row['attempt_count'] as int? ?? 0,
          nextRetryAt: row['next_retry_at'] != null ? DateTime.parse(row['next_retry_at'] as String) : null,
          lastError: row['last_error'] as String?,
          createdAt: DateTime.parse(row['created_at'] as String),
        ),
    ];
  }

  @override
  Future<void> upsertMutation(PendingMutation mutation) async {
    final db = await _open();
    await db.insert('pending_mutations', {
      'id': mutation.id,
      'user_id': mutation.userId,
      'operation': mutation.operation,
      'method': mutation.method,
      'path': mutation.path,
      'body_json': jsonEncode(mutation.body),
      'entity_version': mutation.entityVersion,
      'planning_version': mutation.planningVersion,
      'idempotency_key': mutation.idempotencyKey,
      'status': mutation.status.name,
      'attempt_count': mutation.attemptCount,
      'next_retry_at': mutation.nextRetryAt?.toUtc().toIso8601String(),
      'last_error': mutation.lastError,
      'created_at': mutation.createdAt.toUtc().toIso8601String(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  @override
  Future<void> removeMutation(String userId, String id) async {
    final db = await _open();
    await db.delete('pending_mutations', where: 'user_id = ? AND id = ?', whereArgs: [userId, id]);
  }

  @override
  Future<void> clearAll() async {
    final db = await _open();
    await db.delete('cache_entries');
    await db.delete('pending_mutations');
  }
}
