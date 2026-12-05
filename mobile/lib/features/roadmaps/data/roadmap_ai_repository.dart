import 'dart:math';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/networking/api_client.dart';
import '../../schedule/data/timetable_import_repository.dart';

@immutable
class ProposedRoadmapItem {
  const ProposedRoadmapItem({
    required this.ref,
    required this.title,
    this.parentRef,
    this.description,
    this.estimatedMinutes,
    this.dependsOn = const [],
    this.selected = true,
  });

  factory ProposedRoadmapItem.fromJson(Map<String, dynamic> json) => ProposedRoadmapItem(
    ref: json['ref'] as String,
    parentRef: json['parent_ref'] as String?,
    title: json['title'] as String,
    description: json['description'] as String?,
    estimatedMinutes: (json['estimated_minutes'] as num?)?.toInt(),
    dependsOn: (json['depends_on'] as List? ?? const []).cast<String>(),
  );

  final String ref;
  final String? parentRef;
  final String title;
  final String? description;
  final int? estimatedMinutes;
  final List<String> dependsOn;
  final bool selected;

  ProposedRoadmapItem copyWith({bool? selected}) => ProposedRoadmapItem(
    ref: ref,
    parentRef: parentRef,
    title: title,
    description: description,
    estimatedMinutes: estimatedMinutes,
    dependsOn: dependsOn,
    selected: selected ?? this.selected,
  );
}

@immutable
class ProposedRoadmapResource {
  const ProposedRoadmapResource({required this.title, required this.url, required this.type});

  factory ProposedRoadmapResource.fromJson(Map<String, dynamic> json) => ProposedRoadmapResource(
    title: json['title'] as String? ?? 'Resource',
    url: json['url'] as String? ?? '',
    type: json['type'] as String? ?? 'website',
  );

  final String title;
  final String url;
  final String type;
}

@immutable
class RoadmapProposal {
  const RoadmapProposal({
    required this.proposalId,
    required this.status,
    required this.summary,
    required this.confidence,
    required this.needsClarification,
    this.clarificationQuestion,
    required this.title,
    this.description,
    this.goalId,
    required this.items,
    this.resources = const [],
  });

  factory RoadmapProposal.fromApi(Map<String, dynamic> json) {
    final p = json['payload'] as Map<String, dynamic>? ?? const {};
    return RoadmapProposal(
      proposalId: json['proposal_id'] as String,
      status: json['status'] as String,
      summary: json['summary'] as String? ?? 'Structured roadmap draft',
      confidence: (json['confidence'] as num?)?.toDouble() ?? 0.75,
      needsClarification: p['needs_clarification'] as bool? ?? false,
      clarificationQuestion: p['clarification_question'] as String?,
      title: p['title'] as String? ?? 'Roadmap',
      description: p['description'] as String?,
      goalId: p['goal_id'] as String?,
      items: [
        for (final raw in (p['items'] as List? ?? const []).cast<Map<String, dynamic>>())
          ProposedRoadmapItem.fromJson(raw),
      ],
      resources: [
        for (final raw in (p['resources'] as List? ?? const []).cast<Map<String, dynamic>>())
          ProposedRoadmapResource.fromJson(raw),
      ],
    );
  }

  final String proposalId;
  final String status;
  final String summary;
  final double confidence;
  final bool needsClarification;
  final String? clarificationQuestion;
  final String title;
  final String? description;
  final String? goalId;
  final List<ProposedRoadmapItem> items;
  final List<ProposedRoadmapResource> resources;
}

@immutable
class RoadmapApplyResult {
  const RoadmapApplyResult({
    required this.roadmapId,
    required this.goalId,
    required this.title,
    required this.description,
    required this.createdItems,
  });

  factory RoadmapApplyResult.fromApi(Map<String, dynamic> json) {
    final applied = json['applied'] as Map<String, dynamic>? ?? const {};
    return RoadmapApplyResult(
      roadmapId: (applied['roadmap_id'] ?? json['entity_id']) as String,
      goalId: applied['goal_id'] as String? ?? '',
      title: applied['title'] as String? ?? 'Roadmap',
      description: applied['description'] as String? ?? '',
      createdItems: (applied['created_items'] as num?)?.toInt() ?? 0,
    );
  }

  final String roadmapId;
  final String goalId;
  final String title;
  final String description;
  final int createdItems;
}

abstract interface class RoadmapAiRepository {
  Future<RoadmapProposal> extractRoadmap({
    String? goalId,
    String? goal,
    String? text,
    String? sourceUrl,
    PickedTimetableFile? file,
  });

  Future<RoadmapApplyResult> confirmProposal({
    required String proposalId,
    required String title,
    String? description,
    String? goalId,
    String? goalTitle,
    required List<String> selectedRefs,
  });

  Future<void> rejectProposal(String proposalId);
}

final roadmapAiRepositoryProvider = Provider<RoadmapAiRepository>(
  (ref) => ApiRoadmapAiRepository(ref.watch(apiClientProvider)),
);

class ApiRoadmapAiRepository implements RoadmapAiRepository {
  ApiRoadmapAiRepository(this._api);

  final Dio _api;
  static final _rand = Random.secure();

  static String _idempotencyKey() =>
      'rm-${DateTime.now().microsecondsSinceEpoch}-${_rand.nextInt(1 << 20).toRadixString(16)}';

  @override
  Future<RoadmapProposal> extractRoadmap({
    String? goalId,
    String? goal,
    String? text,
    String? sourceUrl,
    PickedTimetableFile? file,
  }) => _guard(() async {
    String? fileId;
    if (file != null) {
      final parts = file.mimeType.split('/');
      final form = FormData.fromMap({
        'file': MultipartFile.fromBytes(
          file.bytes,
          filename: file.filename,
          contentType: DioMediaType(parts[0], parts[1]),
        ),
      });
      final uploaded = await _api.post<Map<String, dynamic>>('/files', data: form);
      fileId = uploaded.data!['id'] as String;
    }

    final start = await _api.post<Map<String, dynamic>>(
      '/ai/extract-roadmap',
      data: {
        'goal_id': ?goalId,
        'goal': ?goal,
        'text': ?text,
        'source_url': ?sourceUrl,
        'file_id': ?fileId,
      },
    );
    final jobId = start.data!['job_id'] as String;

    var job = (await _api.get<Map<String, dynamic>>('/jobs/$jobId')).data!;
    for (var attempt = 0; attempt < 120 && (job['status'] == 'queued' || job['status'] == 'running'); attempt++) {
      await Future<void>.delayed(const Duration(milliseconds: 450));
      job = (await _api.get<Map<String, dynamic>>('/jobs/$jobId')).data!;
    }
    if (job['status'] == 'queued' || job['status'] == 'running') {
      throw const ApiException('POLL_TIMEOUT', 'Roadmap generation timed out. Try again shortly.');
    }
    if (job['status'] == 'failed') {
      final msg = job['error'] as String? ?? 'Could not structure this roadmap.';
      throw ApiException('AI_EXTRACTION_FAILED', msg);
    }
    final result = job['result'] as Map<String, dynamic>;
    final proposalId = result['proposal_id'] as String;
    final proposalRes = await _api.get<Map<String, dynamic>>('/ai/proposals/$proposalId');
    return RoadmapProposal.fromApi(proposalRes.data!);
  });

  @override
  Future<RoadmapApplyResult> confirmProposal({
    required String proposalId,
    required String title,
    String? description,
    String? goalId,
    String? goalTitle,
    required List<String> selectedRefs,
  }) => _guard(() async {
    final res = await _api.post<Map<String, dynamic>>(
      '/ai/proposals/$proposalId/confirm',
      options: Options(headers: {'Idempotency-Key': _idempotencyKey()}),
      data: {
        'title': title,
        'description': ?description,
        'goal_id': ?goalId,
        'goal_title': ?goalTitle,
        'selected_refs': selectedRefs,
      },
    );
    return RoadmapApplyResult.fromApi(res.data!);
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
