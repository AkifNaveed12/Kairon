import 'dart:async';
import 'dart:math';

import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/networking/api_client.dart';

@immutable
class PickedTimetableFile {
  const PickedTimetableFile({required this.filename, required this.mimeType, required this.bytes});

  final String filename;
  final String mimeType;
  final Uint8List bytes;
}

abstract interface class TimetableFilePicker {
  Future<PickedTimetableFile?> pick();
}

final timetableFilePickerProvider = Provider<TimetableFilePicker>((_) => DeviceTimetableFilePicker());

class DeviceTimetableFilePicker implements TimetableFilePicker {
  @override
  Future<PickedTimetableFile?> pick() async {
    final res = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['pdf', 'png', 'jpg', 'jpeg', 'xlsx', 'csv'],
    );
    final file = res.singleOrNull;
    if (file == null) return null;
    final bytes = await file.readAsBytes();
    if (bytes.isEmpty) return null;
    final ext = (file.extension ?? '').toLowerCase();
    final mime = switch (ext) {
      'pdf' => 'application/pdf',
      'png' => 'image/png',
      'xlsx' => 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      'csv' => 'text/csv',
      _ => 'image/jpeg',
    };
    return PickedTimetableFile(filename: file.name, mimeType: mime, bytes: bytes);
  }
}

@immutable
class ExtractedClassItem {
  const ExtractedClassItem({
    required this.id,
    required this.title,
    required this.weekday,
    required this.startTime,
    required this.endTime,
    this.location,
    this.conflicts = const [],
    this.selected = true,
  });

  factory ExtractedClassItem.fromJson(Map<String, dynamic> json) {
    final conflicts = (json['conflicts'] as List? ?? const []).cast<String>();
    return ExtractedClassItem(
      id: json['id'] as String,
      title: json['title'] as String,
      weekday: (json['weekday'] as num).toInt(),
      startTime: json['start_time'] as String,
      endTime: json['end_time'] as String,
      location: json['location'] as String?,
      conflicts: conflicts,
      selected: conflicts.isEmpty,
    );
  }

  final String id;
  final String title;
  final int weekday;
  final String startTime;
  final String endTime;
  final String? location;
  final List<String> conflicts;
  final bool selected;

  bool get hasConflict => conflicts.isNotEmpty;

  String get weekdayLabel => switch (weekday) {
    1 => 'Mon',
    2 => 'Tue',
    3 => 'Wed',
    4 => 'Thu',
    5 => 'Fri',
    6 => 'Sat',
    7 => 'Sun',
    _ => 'Day',
  };

  ExtractedClassItem copyWith({bool? selected}) => ExtractedClassItem(
    id: id,
    title: title,
    weekday: weekday,
    startTime: startTime,
    endTime: endTime,
    location: location,
    conflicts: conflicts,
    selected: selected ?? this.selected,
  );

  Map<String, dynamic> toConfirmJson() => {
    'id': id,
    'title': title,
    'weekday': weekday,
    'start_time': startTime,
    'end_time': endTime,
    'location': ?location,
  };
}

@immutable
class TimetableImportResult {
  const TimetableImportResult({
    required this.importId,
    required this.status,
    required this.events,
    this.deduplicated = false,
    this.errors = const [],
  });

  factory TimetableImportResult.fromJson(Map<String, dynamic> json) => TimetableImportResult(
    importId: json['import_id'] as String,
    status: json['status'] as String,
    deduplicated: json['deduplicated'] as bool? ?? false,
    events: [
      for (final e in (json['events'] as List? ?? const []).cast<Map<String, dynamic>>())
        ExtractedClassItem.fromJson(e),
    ],
    errors: (json['errors'] as List? ?? const []).cast<String>(),
  );

  final String importId;
  final String status;
  final bool deduplicated;
  final List<ExtractedClassItem> events;
  final List<String> errors;
}

abstract interface class TimetableImportRepository {
  /// [replacePrevious]: this timetable replaces the classes of earlier imports (routines and manual entries stay).
  Future<TimetableImportResult> uploadAndExtract(PickedTimetableFile file, {bool replacePrevious = false});
  Future<void> confirm(String importId, List<ExtractedClassItem> selected, {bool replacePrevious = false});
  Future<void> reject(String importId);
}

final timetableImportRepositoryProvider = Provider<TimetableImportRepository>(
  (ref) => ApiTimetableImportRepository(ref.watch(apiClientProvider)),
);

class ApiTimetableImportRepository implements TimetableImportRepository {
  ApiTimetableImportRepository(this._api, {this.pollBudget = const Duration(minutes: 4)});

  /// How long to wait for the server to finish extracting before reporting a timeout.
  final Duration pollBudget;

  final Dio _api;
  static final _rand = Random.secure();

  static String _idempotencyKey() =>
      'tt-${DateTime.now().microsecondsSinceEpoch}-${_rand.nextInt(1 << 20).toRadixString(16)}';

  @override
  Future<TimetableImportResult> uploadAndExtract(PickedTimetableFile file, {bool replacePrevious = false}) =>
      _guard(() async {
    final parts = file.mimeType.split('/');
    final form = FormData.fromMap({
      'file': MultipartFile.fromBytes(
        file.bytes,
        filename: file.filename,
        contentType: DioMediaType(parts[0], parts[1]),
      ),
      if (replacePrevious) 'replace': 'true',
    });
    final startRes = await _api.post<Map<String, dynamic>>('/timetable/import', data: form, options: fileUploadOptions());
    var current = TimetableImportResult.fromJson(startRes.data!);
    // Vision extraction runs server-side: usually 17-36 s, capped at ~150 s across fallback models. Poll on a
    // wall-clock budget (not a fixed attempt count) with gentle backoff so a slow model still finishes.
    final deadline = DateTime.now().add(pollBudget);
    var delay = const Duration(milliseconds: 600);
    while (current.status == 'processing' && DateTime.now().isBefore(deadline)) {
      await Future<void>.delayed(delay);
      final pollRes = await _api.get<Map<String, dynamic>>('/timetable/imports/${current.importId}');
      current = TimetableImportResult.fromJson(pollRes.data!);
      if (delay < const Duration(seconds: 3)) delay *= 1.5;
    }
    if (current.status == 'processing') {
      throw const ApiException('POLL_TIMEOUT', 'Timetable extraction timed out. Try again shortly.');
    }
    if (current.status == 'failed') {
      final msg = current.errors.firstOrNull ?? 'Could not extract classes from this timetable.';
      throw ApiException('EXTRACTION_FAILED', msg);
    }
    return current;
  });

  @override
  Future<void> confirm(String importId, List<ExtractedClassItem> selected, {bool replacePrevious = false}) =>
      _guard(() async {
    await _api.post<void>(
      '/timetable/imports/$importId/confirm',
      options: Options(headers: {'Idempotency-Key': _idempotencyKey()}),
      data: {
        'events': [for (final item in selected) item.toConfirmJson()],
        if (replacePrevious) 'replace_previous': true,
      },
    );
  });

  @override
  Future<void> reject(String importId) =>
      _guard(() => _api.post<void>('/timetable/imports/$importId/reject'));

  Future<T> _guard<T>(Future<T> Function() fn) async {
    try {
      return await fn();
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }
}
