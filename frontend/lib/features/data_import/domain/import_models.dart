import 'dart:typed_data';

import 'import_kind.dart';

class ImportTarget {
  const ImportTarget({required this.id, required this.name});

  final String id;
  final String name;
}

class ImportRow {
  const ImportRow({
    required this.line,
    required this.label,
    required this.errors,
    this.replacing = false,
  });

  final int line;
  final String label;
  final List<String> errors;
  final bool replacing;

  bool get hasErrors => errors.isNotEmpty;

  factory ImportRow.fromJson(Map<String, dynamic> json) {
    return ImportRow(
      line: (json['line'] as num?)?.toInt() ?? 0,
      // Teams and fields use "name"; preferences use "team".
      label: (json['name'] ?? json['team'] ?? '').toString(),
      replacing: json['replacing'] as bool? ?? false,
      errors: ((json['errors'] as List?) ?? const <dynamic>[]).map((e) => e.toString()).toList(),
    );
  }
}

class ImportPreview {
  const ImportPreview({
    required this.sha256,
    required this.count,
    required this.valid,
    required this.rows,
  });

  final String sha256;
  final int count;
  final bool valid;
  final List<ImportRow> rows;

  int get errorRows => rows.where((row) => row.hasErrors).length;

  factory ImportPreview.fromJson(Map<String, dynamic> json) {
    return ImportPreview(
      sha256: json['sha256'] as String,
      count: (json['count'] as num).toInt(),
      valid: json['valid'] as bool,
      rows: ((json['rows'] as List?) ?? const <dynamic>[])
          .map((e) => ImportRow.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
    );
  }
}

class ImportResult {
  const ImportResult({required this.created, this.replaced = 0});

  final int created;
  final int replaced;

  factory ImportResult.fromJson(Map<String, dynamic> json) {
    return ImportResult(
      created: (json['created'] as num?)?.toInt() ?? 0,
      replaced: (json['replaced'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Immutable state of the import flow.
class ImportState {
  const ImportState({
    this.kind = ImportKind.teams,
    this.targets = const <ImportTarget>[],
    this.targetsLoading = false,
    this.targetId,
    this.fileName,
    this.fileSize,
    this.content,
    this.preview,
    this.replaceExisting = false,
    this.busy = false,
    this.error,
    this.result,
  });

  final ImportKind kind;
  final List<ImportTarget> targets;
  final bool targetsLoading;
  final String? targetId;
  final String? fileName;
  final int? fileSize;

  /// Decoded CSV text; sent as-is to the preview and confirm endpoints.
  final String? content;
  final ImportPreview? preview;
  final bool replaceExisting;
  final bool busy;
  final String? error;
  final ImportResult? result;

  bool get hasTarget => !kind.needsTarget || targetId != null;
  bool get canPreview => content != null && hasTarget && !busy && !targetsLoading;
  bool get canConfirm => preview != null && preview!.valid && hasTarget && !busy;

  ImportState copyWith({
    ImportKind? kind,
    List<ImportTarget>? targets,
    bool? targetsLoading,
    String? targetId,
    bool clearTarget = false,
    String? fileName,
    int? fileSize,
    String? content,
    bool clearFile = false,
    ImportPreview? preview,
    bool clearPreview = false,
    bool? replaceExisting,
    bool? busy,
    String? error,
    bool clearError = false,
    ImportResult? result,
    bool clearResult = false,
  }) {
    return ImportState(
      kind: kind ?? this.kind,
      targets: targets ?? this.targets,
      targetsLoading: targetsLoading ?? this.targetsLoading,
      targetId: clearTarget ? null : (targetId ?? this.targetId),
      fileName: clearFile ? null : (fileName ?? this.fileName),
      fileSize: clearFile ? null : (fileSize ?? this.fileSize),
      content: clearFile ? null : (content ?? this.content),
      preview: clearPreview ? null : (preview ?? this.preview),
      replaceExisting: replaceExisting ?? this.replaceExisting,
      busy: busy ?? this.busy,
      error: clearError ? null : (error ?? this.error),
      result: clearResult ? null : (result ?? this.result),
    );
  }
}

/// Reads the bytes of a picked file; injected so the controller can be tested without plugins.
typedef ReadFileBytes = Future<Uint8List> Function();
