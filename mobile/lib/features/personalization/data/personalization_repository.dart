import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/networking/api_client.dart';

@immutable
class BehaviorSignal {
  const BehaviorSignal({
    required this.signalType,
    required this.label,
    required this.summary,
    required this.confidence,
    required this.sampleCount,
    required this.windowDays,
    this.value,
  });

  factory BehaviorSignal.fromJson(Map<String, dynamic> json) => BehaviorSignal(
    signalType: json['signal_type'] as String,
    label: json['label'] as String,
    summary: json['summary'] as String,
    confidence: json['confidence'] as String,
    sampleCount: (json['sample_count'] as num).toInt(),
    windowDays: (json['window_days'] as num).toInt(),
    value: json['value'],
  );

  final String signalType;
  final String label;
  final String summary;
  final String confidence;
  final int sampleCount;
  final int windowDays;
  final Object? value;
}

@immutable
class PersonalizationProposal {
  const PersonalizationProposal({
    required this.id,
    required this.category,
    required this.title,
    required this.explanation,
    required this.status,
  });

  factory PersonalizationProposal.fromJson(Map<String, dynamic> json) => PersonalizationProposal(
    id: json['id'] as String,
    category: json['category'] as String,
    title: json['title'] as String,
    explanation: json['explanation'] as String,
    status: json['status'] as String,
  );

  final String id;
  final String category;
  final String title;
  final String explanation;
  final String status;
}

@immutable
class PersonalizationState {
  const PersonalizationState({
    this.enabled = true,
    this.preferredWindow,
    this.sampleCount = 0,
    this.signals = const [],
    this.proposals = const [],
  });

  factory PersonalizationState.fromJson(Map<String, dynamic> json) => PersonalizationState(
    enabled: json['enabled'] as bool? ?? true,
    preferredWindow: json['preferred_window'] as String?,
    sampleCount: (json['sample_count'] as num?)?.toInt() ?? 0,
    signals: [for (final s in (json['signals'] as List? ?? const []).cast<Map<String, dynamic>>()) BehaviorSignal.fromJson(s)],
    proposals: [
      for (final p in (json['proposals'] as List? ?? const []).cast<Map<String, dynamic>>())
        PersonalizationProposal.fromJson(p),
    ],
  );

  final bool enabled;
  final String? preferredWindow;
  final int sampleCount;
  final List<BehaviorSignal> signals;
  final List<PersonalizationProposal> proposals;
}

abstract interface class PersonalizationRepository {
  Future<PersonalizationState> fetch();
  Future<PersonalizationState> recompute();
  Future<PersonalizationState> setEnabled({required bool enabled});
  Future<void> acceptProposal(String id);
  Future<void> rejectProposal(String id);
}

final personalizationRepositoryProvider = Provider<PersonalizationRepository>(
  (ref) => ApiPersonalizationRepository(ref.watch(apiClientProvider)),
);

final personalizationProvider = FutureProvider.autoDispose<PersonalizationState>(
  (ref) => ref.watch(personalizationRepositoryProvider).fetch(),
);

class ApiPersonalizationRepository implements PersonalizationRepository {
  ApiPersonalizationRepository(this._api);

  final Dio _api;

  @override
  Future<PersonalizationState> fetch() => _guard(() async {
    final res = await _api.get<Map<String, dynamic>>('/personalization');
    return PersonalizationState.fromJson(res.data!);
  });

  @override
  Future<PersonalizationState> recompute() => _guard(() async {
    final res = await _api.post<Map<String, dynamic>>('/personalization/recompute');
    return PersonalizationState.fromJson(res.data!);
  });

  @override
  Future<PersonalizationState> setEnabled({required bool enabled}) => _guard(() async {
    final res = await _api.patch<Map<String, dynamic>>('/personalization/settings', data: {'enabled': enabled});
    return PersonalizationState.fromJson(res.data!);
  });

  @override
  Future<void> acceptProposal(String id) =>
      _guard(() => _api.post<void>('/personalization/proposals/$id/accept'));

  @override
  Future<void> rejectProposal(String id) =>
      _guard(() => _api.post<void>('/personalization/proposals/$id/reject'));

  Future<T> _guard<T>(Future<T> Function() run) async {
    try {
      return await run();
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }
}
