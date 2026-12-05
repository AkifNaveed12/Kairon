import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/networking/api_client.dart';

/// Server categories (planning.md §35) with the label shown in preferences.
const notificationCategories = {
  'schedule_change': 'Plan changes from calendar sync',
  'weekly_review': 'Weekly review',
  'session_reminder': 'Session reminders',
  'deadline_warning': 'Deadline reminders',
  'missed_session': 'Missed sessions',
  'integration': 'Integration problems',
};

@immutable
class AppNotification {
  const AppNotification({
    required this.id,
    required this.category,
    required this.title,
    required this.at,
    this.body,
    this.deepLink,
    this.read = false,
  });

  factory AppNotification.fromJson(Map<String, dynamic> json) => AppNotification(
    id: json['id'] as String,
    category: json['category'] as String,
    title: json['title'] as String,
    body: json['body'] as String?,
    deepLink: json['deep_link'] as String?,
    read: json['read_at'] != null,
    at: DateTime.parse(json['visible_at'] as String).toLocal(),
  );

  final String id;
  final String category;
  final String title;
  final String? body;
  final String? deepLink;
  final bool read;
  final DateTime at;
}

@immutable
class NotificationFeed {
  const NotificationFeed({this.items = const [], this.unread = 0});
  final List<AppNotification> items;
  final int unread;
}

@immutable
class NotificationPrefs {
  const NotificationPrefs({this.disabled = const {}, this.quietStart, this.quietEnd});

  factory NotificationPrefs.fromJson(Map<String, dynamic> json) => NotificationPrefs(
    disabled: {...(json['disabled_categories'] as List? ?? const []).cast<String>()},
    quietStart: _time(json['quiet_hours_start']),
    quietEnd: _time(json['quiet_hours_end']),
  );

  final Set<String> disabled;
  final TimeOfDay? quietStart;
  final TimeOfDay? quietEnd;

  bool get hasQuietHours => quietStart != null && quietEnd != null;

  /// True when local [t] falls inside quiet hours (windows may cross midnight).
  bool isQuiet(DateTime t) {
    if (!hasQuietHours) return false;
    final m = t.hour * 60 + t.minute;
    final s = quietStart!.hour * 60 + quietStart!.minute;
    final e = quietEnd!.hour * 60 + quietEnd!.minute;
    return s < e ? m >= s && m < e : m >= s || m < e;
  }

  Map<String, dynamic> toJson() => {
    'disabled_categories': disabled.toList()..sort(),
    'quiet_hours_start': _hhmm(quietStart),
    'quiet_hours_end': _hhmm(quietEnd),
  };

  static TimeOfDay? _time(Object? raw) {
    if (raw is! String || raw.length < 5) return null;
    return TimeOfDay(hour: int.parse(raw.substring(0, 2)), minute: int.parse(raw.substring(3, 5)));
  }

  static String? _hhmm(TimeOfDay? t) =>
      t == null ? null : '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
}

abstract interface class NotificationsRepository {
  Future<NotificationFeed> feed();
  Future<void> markRead(String id);
  Future<void> dismiss(String id);
  Future<void> markAllRead();
  Future<NotificationPrefs> preferences();
  Future<NotificationPrefs> savePreferences(NotificationPrefs prefs);
}

final notificationsRepositoryProvider = Provider<NotificationsRepository>(
  (ref) => ApiNotificationsRepository(ref.watch(apiClientProvider)),
);

/// Realtime and device reminders need Supabase and platform plugins; only `main.dart` turns this on.
final deviceNotificationsEnabledProvider = Provider<bool>((_) => false);

final notificationsProvider = AsyncNotifierProvider<NotificationsNotifier, NotificationFeed>(
  NotificationsNotifier.new,
);

class NotificationsNotifier extends AsyncNotifier<NotificationFeed> {
  NotificationsRepository get _repo => ref.read(notificationsRepositoryProvider);

  @override
  Future<NotificationFeed> build() => ref.watch(notificationsRepositoryProvider).feed();

  Future<void> _then(Future<void> Function() action) async {
    await action();
    state = await AsyncValue.guard(_repo.feed);
  }

  Future<void> markRead(String id) => _then(() => _repo.markRead(id));
  Future<void> dismiss(String id) => _then(() => _repo.dismiss(id));
  Future<void> markAllRead() => _then(_repo.markAllRead);
}

final notificationPrefsProvider = FutureProvider<NotificationPrefs>(
  (ref) => ref.watch(notificationsRepositoryProvider).preferences(),
);

/// While the app is open, new notifications arrive through Supabase Realtime (RLS limits events to the owner).
final notificationsRealtimeProvider = Provider<void>((ref) {
  if (!ref.watch(deviceNotificationsEnabledProvider)) return;
  final client = Supabase.instance.client;
  final uid = client.auth.currentUser?.id;
  if (uid == null) return;
  final channel = client
      .channel('notifications:$uid')
      .onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'notifications',
        filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'user_id', value: uid),
        callback: (_) => ref.invalidate(notificationsProvider),
      )
      .subscribe();
  ref.onDispose(() => client.removeChannel(channel));
});

class ApiNotificationsRepository implements NotificationsRepository {
  ApiNotificationsRepository(this._api);

  final Dio _api;

  @override
  Future<NotificationFeed> feed() => _guard(() async {
    final data = (await _api.get<Map<String, dynamic>>('/notifications')).data!;
    return NotificationFeed(
      items: [for (final n in (data['items'] as List).cast<Map<String, dynamic>>()) AppNotification.fromJson(n)],
      unread: (data['unread_count'] as num).toInt(),
    );
  });

  @override
  Future<void> markRead(String id) => _guard(() => _api.post<void>('/notifications/$id/read'));

  @override
  Future<void> dismiss(String id) => _guard(() => _api.post<void>('/notifications/$id/dismiss'));

  @override
  Future<void> markAllRead() => _guard(() => _api.post<void>('/notifications/read-all'));

  @override
  Future<NotificationPrefs> preferences() => _guard(
    () async => NotificationPrefs.fromJson((await _api.get<Map<String, dynamic>>('/notifications/preferences')).data!),
  );

  @override
  Future<NotificationPrefs> savePreferences(NotificationPrefs prefs) => _guard(() async {
    final res = await _api.put<Map<String, dynamic>>('/notifications/preferences', data: prefs.toJson());
    return NotificationPrefs.fromJson(res.data!);
  });

  Future<T> _guard<T>(Future<T> Function() fn) async {
    try {
      return await fn();
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }
}
