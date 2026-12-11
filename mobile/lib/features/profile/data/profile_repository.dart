import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utilities/cache_for.dart';
import '../../../core/networking/api_client.dart';
import '../../../core/sync/sync_controller.dart';
import '../../../core/utilities/date_time_utils.dart';

enum DayMode {
  minimum('minimum', 'Minimum viable'),
  normal('normal', 'Normal'),
  deepWork('deep_work', 'Deep work');

  const DayMode(this.apiValue, this.label);
  final String apiValue;
  final String label;

  static DayMode fromApi(String? value) => switch (value) {
    'minimum' => DayMode.minimum,
    'deep_work' => DayMode.deepWork,
    _ => DayMode.normal,
  };
}

@immutable
class PlanningPreferences {
  const PlanningPreferences({
    this.dayMode = DayMode.normal,
    this.minimumDayMinutes = 60,
    this.normalDayMinutes = 180,
    this.deepWorkDayMinutes = 300,
    this.preferredSessionMinutes = 60,
    this.breakMinutes = 10,
    this.latestWorkTime = '22:00',
    this.sleepStart = '23:00',
    this.sleepEnd = '07:00',
    this.maxSleepDelayMinutes = 0,
  });

  factory PlanningPreferences.fromJson(Map<String, dynamic>? json) {
    final map = json ?? const <String, dynamic>{};
    return PlanningPreferences(
      dayMode: DayMode.fromApi(map['day_mode'] as String?),
      minimumDayMinutes: (map['minimum_day_minutes'] as num?)?.toInt() ?? 60,
      normalDayMinutes: (map['normal_day_minutes'] as num?)?.toInt() ?? 180,
      deepWorkDayMinutes: (map['deep_work_day_minutes'] as num?)?.toInt() ?? 300,
      preferredSessionMinutes: (map['preferred_session_minutes'] as num?)?.toInt() ?? 60,
      breakMinutes: (map['break_minutes'] as num?)?.toInt() ?? 10,
      latestWorkTime: map['latest_work_time'] as String? ?? '22:00',
      sleepStart: map['sleep_start'] as String? ?? '23:00',
      sleepEnd: map['sleep_end'] as String? ?? '07:00',
      maxSleepDelayMinutes: (map['max_sleep_delay_minutes'] as num?)?.toInt() ?? 0,
    );
  }

  final DayMode dayMode;
  final int minimumDayMinutes;
  final int normalDayMinutes;
  final int deepWorkDayMinutes;
  final int preferredSessionMinutes;
  final int breakMinutes;
  final String latestWorkTime;
  final String sleepStart;
  final String sleepEnd;

  /// How far past bedtime Kairon may plan, and only to keep a weekly goal from falling short.
  final int maxSleepDelayMinutes;

  int get activeDayBudgetMinutes => switch (dayMode) {
    DayMode.minimum => minimumDayMinutes,
    DayMode.normal => normalDayMinutes,
    DayMode.deepWork => deepWorkDayMinutes,
  };

  String get summaryLabel =>
      '${dayMode.label} (${formatDuration(Duration(minutes: activeDayBudgetMinutes))}/day) · ${preferredSessionMinutes}m · Sleep $sleepStart–$sleepEnd';

  PlanningPreferences copyWith({
    DayMode? dayMode,
    int? minimumDayMinutes,
    int? normalDayMinutes,
    int? deepWorkDayMinutes,
    int? preferredSessionMinutes,
    int? breakMinutes,
    String? latestWorkTime,
    String? sleepStart,
    String? sleepEnd,
    int? maxSleepDelayMinutes,
  }) => PlanningPreferences(
    dayMode: dayMode ?? this.dayMode,
    minimumDayMinutes: minimumDayMinutes ?? this.minimumDayMinutes,
    normalDayMinutes: normalDayMinutes ?? this.normalDayMinutes,
    deepWorkDayMinutes: deepWorkDayMinutes ?? this.deepWorkDayMinutes,
    preferredSessionMinutes: preferredSessionMinutes ?? this.preferredSessionMinutes,
    breakMinutes: breakMinutes ?? this.breakMinutes,
    latestWorkTime: latestWorkTime ?? this.latestWorkTime,
    sleepStart: sleepStart ?? this.sleepStart,
    sleepEnd: sleepEnd ?? this.sleepEnd,
    maxSleepDelayMinutes: maxSleepDelayMinutes ?? this.maxSleepDelayMinutes,
  );

  Map<String, dynamic> toJson() => {
    'day_mode': dayMode.apiValue,
    'minimum_day_minutes': minimumDayMinutes,
    'normal_day_minutes': normalDayMinutes,
    'deep_work_day_minutes': deepWorkDayMinutes,
    'preferred_session_minutes': preferredSessionMinutes,
    'break_minutes': breakMinutes,
    'latest_work_time': latestWorkTime,
    'sleep_start': sleepStart,
    'sleep_end': sleepEnd,
    'max_sleep_delay_minutes': maxSleepDelayMinutes,
  };

  static int? _parseMinutes(String hhmm) {
    final parts = hhmm.split(':');
    if (parts.length != 2) return null;
    final h = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    if (h == null || m == null || h < 0 || h > 23 || m < 0 || m > 59) return null;
    return h * 60 + m;
  }

  /// Mirrors backend validation rules so conflicting settings fail before saving.
  String? validate() {
    if (minimumDayMinutes < 15 || minimumDayMinutes > 480) {
      return 'Minimum day length must be between 15 and 480 minutes.';
    }
    if (normalDayMinutes < 30 || normalDayMinutes > 720) {
      return 'Normal day length must be between 30 and 720 minutes.';
    }
    if (deepWorkDayMinutes < 60 || deepWorkDayMinutes > 960) {
      return 'Deep-work day length must be between 60 and 960 minutes.';
    }
    if (minimumDayMinutes > normalDayMinutes) {
      return 'Minimum day length cannot exceed normal day length.';
    }
    if (normalDayMinutes > deepWorkDayMinutes) {
      return 'Deep-work day length must be at least normal day length.';
    }
    if (preferredSessionMinutes < 25 || preferredSessionMinutes > 120) {
      return 'Preferred session length must be between 25 and 120 minutes.';
    }
    if (breakMinutes < 0 || breakMinutes > 60) {
      return 'Break length must be between 0 and 60 minutes.';
    }
    final cutoff = _parseMinutes(latestWorkTime);
    final sStart = _parseMinutes(sleepStart);
    final sEnd = _parseMinutes(sleepEnd);
    if (cutoff == null || sStart == null || sEnd == null) {
      return 'Enter valid 24-hour HH:MM times.';
    }
    final sleepSpan = (sEnd - sStart) % (24 * 60);
    if (sleepSpan == 0 || sleepSpan < 240 || sleepSpan > 840) {
      return 'Sleep window must be between 4 and 14 hours.';
    }
    final insideSleep = sStart < sEnd ? (cutoff > sStart && cutoff < sEnd) : (cutoff > sStart || cutoff < sEnd);
    if (insideSleep) {
      return 'Latest work cutoff conflicts with your sleep window.';
    }
    return null;
  }
}

@immutable
class Profile {
  const Profile({
    required this.id,
    required this.displayName,
    required this.domains,
    required this.onboardingCompleted,
    this.preferences = const PlanningPreferences(),
    this.version = 1,
  });

  factory Profile.fromJson(Map<String, dynamic> json) => Profile(
    id: json['id'] as String,
    displayName: json['display_name'] as String?,
    domains: (json['domains'] as List).cast<String>(),
    onboardingCompleted: json['onboarding_completed'] as bool,
    preferences: PlanningPreferences.fromJson(json['preferences'] as Map<String, dynamic>?),
    version: json['version'] as int? ?? 1,
  );

  final String id;
  final String? displayName;
  final List<String> domains;
  final bool onboardingCompleted;
  final PlanningPreferences preferences;
  final int version;

  Map<String, dynamic> toJson() => {
    'id': id,
    'display_name': displayName,
    'domains': domains,
    'onboarding_completed': onboardingCompleted,
    'preferences': preferences.toJson(),
    'version': version,
  };
}

abstract interface class ProfileRepository {
  Future<Profile> fetch();
  Future<Profile> update({
    List<String>? domains,
    String? timezone,
    bool? onboardingCompleted,
    PlanningPreferences? preferences,
    String? displayName,
  });

  /// A displayable photo URL (short-lived for an uploaded photo), or null.
  Future<String?> avatarUrl();

  /// PNG/JPEG up to 5 MB; returns the new photo's URL.
  Future<String?> uploadAvatar(Uint8List bytes, {required String filename, required String mimeType});
  Future<void> removeAvatar();

  /// Everything Kairon stores about the user, as JSON bytes.
  Future<Uint8List> exportData();
}

final avatarUrlProvider = FutureProvider.autoDispose<String?>((ref) async {
  try {
    return await ref.watch(profileRepositoryProvider).avatarUrl();
  } on Object {
    return null; // offline: show initials
  }
});

final profileRepositoryProvider = Provider<ProfileRepository>(
  (ref) => ApiProfileRepository(ref.watch(apiClientProvider), ref.read(syncControllerProvider.notifier)),
);

final profileProvider = FutureProvider.autoDispose<Profile>((ref) {
  ref.cacheFor(const Duration(minutes: 5));
  ref.watch(syncControllerProvider.select((s) => s.syncRevision));
  return ref.watch(profileRepositoryProvider).fetch();
});

class ApiProfileRepository implements ProfileRepository {
  ApiProfileRepository(this._api, [this._sync]);

  final Dio _api;
  final SyncController? _sync;

  static const _cacheKey = 'profile';

  @override
  Future<Profile> fetch() async {
    try {
      final res = await _api.get<Map<String, dynamic>>('/profile');
      final data = res.data!;
      await _sync?.writeCache(_cacheKey, data);
      _sync?.recordOnlineSuccess();
      return Profile.fromJson(data);
    } on DioException catch (e) {
      if (isNetworkDioError(e)) {
        _sync?.recordNetworkFailure();
        final cached = await _sync?.readCache(_cacheKey);
        if (cached != null) return Profile.fromJson(cached.payload);
      }
      throw ApiException.fromDio(e);
    }
  }

  @override
  Future<Profile> update({
    List<String>? domains,
    String? timezone,
    bool? onboardingCompleted,
    PlanningPreferences? preferences,
    String? displayName,
  }) async {
    final body = {
      'display_name': ?displayName,
      'domains': ?domains,
      'timezone': ?timezone,
      'onboarding_completed': ?onboardingCompleted,
      'preferences': ?preferences?.toJson(),
    };
    try {
      final res = await _api.patch<Map<String, dynamic>>('/profile', data: body);
      final data = res.data!;
      await _sync?.writeCache(_cacheKey, data);
      _sync?.recordOnlineSuccess();
      return Profile.fromJson(data);
    } on DioException catch (e) {
      if (isNetworkDioError(e) && _sync != null) {
        final cached = await _sync.readCache(_cacheKey);
        final cachedVersion = cached?.payload['version'] as int?;
        await _sync.enqueue(
          operation: 'profile.update',
          method: 'PATCH',
          path: '/profile',
          body: body,
          entityVersion: cachedVersion,
        );
        if (cached != null) {
          final merged = {
            ...cached.payload,
            'domains': ?domains,
            'onboarding_completed': ?onboardingCompleted,
            if (preferences != null) 'preferences': preferences.toJson(),
          };
          await _sync.writeCache(_cacheKey, merged, markOnline: false);
          _sync.recordNetworkFailure();
          return Profile.fromJson(merged);
        }
        _sync.recordNetworkFailure();
      }
      throw ApiException.fromDio(e);
    }
  }

  @override
  Future<String?> avatarUrl() => _wrap(() async {
    final res = await _api.get<Map<String, dynamic>>('/profile/avatar');
    return res.data!['url'] as String?;
  });

  @override
  Future<String?> uploadAvatar(Uint8List bytes, {required String filename, required String mimeType}) =>
      _wrap(() async {
        final parts = mimeType.split('/');
        final form = FormData.fromMap({
          'file': MultipartFile.fromBytes(bytes, filename: filename, contentType: DioMediaType(parts[0], parts[1])),
        });
        final res = await _api.put<Map<String, dynamic>>('/profile/avatar', data: form);
        return res.data!['url'] as String?;
      });

  @override
  Future<void> removeAvatar() => _wrap(() => _api.delete<void>('/profile/avatar'));

  @override
  Future<Uint8List> exportData() => _wrap(() async {
    final res = await _api.get<List<int>>('/account/export', options: Options(responseType: ResponseType.bytes));
    return Uint8List.fromList(res.data!);
  });

  static Future<T> _wrap<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }
}
