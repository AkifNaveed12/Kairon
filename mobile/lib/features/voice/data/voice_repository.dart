import 'dart:math';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/networking/api_client.dart';

@immutable
class VoiceProposal {
  const VoiceProposal({
    required this.proposalId,
    required this.status,
    required this.summary,
    required this.confidence,
    required this.needsClarification,
    required this.intentType,
    required this.title,
    this.clarificationQuestion,
    this.description,
    this.priority = 'normal',
    this.preferredDurationMinutes,
    this.targetWindowWeeks,
    this.weekdays,
    this.startTime,
    this.endTime,
  });

  factory VoiceProposal.fromJson(Map<String, dynamic> json) {
    final intent = json['intent'] as Map<String, dynamic>;
    final data = intent['data'] as Map<String, dynamic>;
    return VoiceProposal(
      proposalId: json['proposal_id'] as String,
      status: json['status'] as String,
      summary: json['summary'] as String,
      confidence: (json['confidence'] as num?)?.toDouble() ?? 0.5,
      needsClarification: json['needs_clarification'] as bool? ?? false,
      clarificationQuestion: json['clarification_question'] as String?,
      intentType: intent['type'] as String,
      title: data['title'] as String,
      description: data['description'] as String?,
      priority: data['priority'] as String? ?? 'normal',
      preferredDurationMinutes: data['preferred_duration_minutes'] as int?,
      targetWindowWeeks: data['target_window_weeks'] as int?,
      weekdays: (data['weekdays'] as List?)?.cast<int>(),
      startTime: data['start_time'] as String?,
      endTime: data['end_time'] as String?,
    );
  }

  final String proposalId;
  final String status;
  final String summary;
  final double confidence;
  final bool needsClarification;
  final String? clarificationQuestion;
  final String intentType;
  final String title;
  final String? description;
  final String priority;
  final int? preferredDurationMinutes;
  final int? targetWindowWeeks;
  final List<int>? weekdays;
  final String? startTime;
  final String? endTime;
}

abstract interface class VoiceRepository {
  Future<String> transcribe(Uint8List audioBytes, {String filename = 'voice.wav', double? durationSeconds});
  Future<VoiceProposal> parseTranscript(String transcript, {String? goalId, String? contextHint});
  Future<void> confirmProposal(String proposalId, {String? title, String? description, String? goalId});
  Future<void> rejectProposal(String proposalId);
}

final voiceRepositoryProvider = Provider<VoiceRepository>((ref) => ApiVoiceRepository(ref.watch(apiClientProvider)));

class ApiVoiceRepository implements VoiceRepository {
  ApiVoiceRepository(this._api);

  final Dio _api;
  static final _rand = Random.secure();

  static String _idempotencyKey() =>
      'voi-${DateTime.now().microsecondsSinceEpoch}-${_rand.nextInt(1 << 20).toRadixString(16)}';

  @override
  Future<String> transcribe(Uint8List audioBytes, {String filename = 'voice.wav', double? durationSeconds}) =>
      _guard(() async {
        final form = FormData.fromMap({
          'file': MultipartFile.fromBytes(audioBytes, filename: filename, contentType: DioMediaType('audio', 'wav')),
          'duration_seconds': ?durationSeconds,
        });
        final res = await _api.post<Map<String, dynamic>>('/ai/voice/transcribe', data: form);
        return res.data!['transcript'] as String;
      });

  @override
  Future<VoiceProposal> parseTranscript(String transcript, {String? goalId, String? contextHint}) => _guard(() async {
    final res = await _api.post<Map<String, dynamic>>(
      '/ai/voice/parse',
      options: Options(headers: {'Idempotency-Key': _idempotencyKey()}),
      data: {'transcript': transcript, 'goal_id': ?goalId, 'context_hint': ?contextHint},
    );
    return VoiceProposal.fromJson(res.data!);
  });

  @override
  Future<void> confirmProposal(String proposalId, {String? title, String? description, String? goalId}) =>
      _guard(() async {
        await _api.post<void>(
          '/ai/proposals/$proposalId/confirm',
          options: Options(headers: {'Idempotency-Key': _idempotencyKey()}),
          data: {'title': ?title, 'description': ?description, 'goal_id': ?goalId},
        );
      });

  @override
  Future<void> rejectProposal(String proposalId) =>
      _guard(() => _api.post<void>('/ai/proposals/$proposalId/reject'));

  Future<T> _guard<T>(Future<T> Function() fn) async {
    try {
      return await fn();
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }
}
