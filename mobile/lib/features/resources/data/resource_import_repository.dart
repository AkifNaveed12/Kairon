import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/networking/api_client.dart';
import '../../../core/networking/job_poller.dart';
import '../../schedule/data/timetable_import_repository.dart';

/// One resource saved (or re-linked) by a bulk import.
@immutable
class ImportedResource {
  const ImportedResource({required this.id, required this.title, required this.type, this.url});

  factory ImportedResource.fromJson(Map<String, dynamic> json) => ImportedResource(
    id: json['id'] as String,
    title: json['title'] as String,
    type: json['type'] as String? ?? 'website',
    url: json['url'] as String?,
  );

  final String id;
  final String title;
  final String type;
  final String? url;
}

@immutable
class ResourceImportResult {
  const ResourceImportResult({required this.resources, required this.createdCount, required this.linkedCount});

  factory ResourceImportResult.fromJson(Map<String, dynamic> json) => ResourceImportResult(
    resources: [
      for (final r in (json['resources'] as List? ?? const []).cast<Map<String, dynamic>>())
        ImportedResource.fromJson(r),
    ],
    createdCount: (json['created_count'] as num?)?.toInt() ?? 0,
    linkedCount: (json['linked_count'] as num?)?.toInt() ?? 0,
  );

  final List<ImportedResource> resources;

  /// New resources saved by this import.
  final int createdCount;

  /// Links the user had already saved; they were attached to the goal instead of being duplicated.
  final int linkedCount;
}

/// S08 "Import links or bookmarks": a pasted reading list / bookmarks export, or a PDF/image (`POST /resources/import`).
abstract interface class ResourceImportRepository {
  Future<ResourceImportResult> importText(String text, {String? goalId});
  Future<ResourceImportResult> importFile(PickedTimetableFile file, {String? goalId});
}

final resourceImportRepositoryProvider = Provider<ResourceImportRepository>(
  (ref) => ApiResourceImportRepository(ref.watch(apiClientProvider)),
);

class ApiResourceImportRepository implements ResourceImportRepository {
  ApiResourceImportRepository(this._api, {this.pollBudget = const Duration(minutes: 4)});

  /// How long to wait for the server to read a file before reporting a timeout.
  final Duration pollBudget;

  final Dio _api;

  @override
  Future<ResourceImportResult> importText(String text, {String? goalId}) => _guard(() async {
    final res = await _api.post<Map<String, dynamic>>('/resources/import', data: {'text': text, 'goal_id': ?goalId});
    return ResourceImportResult.fromJson(res.data!);
  });

  @override
  Future<ResourceImportResult> importFile(PickedTimetableFile file, {String? goalId}) => _guard(() async {
    final parts = file.mimeType.split('/');
    final form = FormData.fromMap({
      'file': MultipartFile.fromBytes(
        file.bytes,
        filename: file.filename,
        contentType: DioMediaType(parts[0], parts[1]),
      ),
    });
    final uploaded = await _api.post<Map<String, dynamic>>('/files', data: form, options: fileUploadOptions());
    final start = await _api.post<Map<String, dynamic>>(
      '/resources/import',
      data: {'file_id': uploaded.data!['id'] as String, 'goal_id': ?goalId},
    );
    final result = await awaitJobResult(
      _api,
      start.data!['job_id'] as String,
      budget: pollBudget,
      timeoutMessage: 'Reading that file took too long. Try again shortly.',
      failureMessage: 'Couldn’t read links from that file. Try pasting them instead.',
    );
    return ResourceImportResult.fromJson(result);
  });

  Future<T> _guard<T>(Future<T> Function() fn) async {
    try {
      return await fn();
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }
}
