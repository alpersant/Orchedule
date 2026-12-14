import 'package:dio/dio.dart';

import '../domain/import_kind.dart';
import '../domain/import_models.dart';

abstract interface class DataImportApi {
  Future<List<ImportTarget>> targets(ImportKind kind);

  Future<ImportPreview> preview({
    required ImportKind kind,
    String? targetId,
    required String csv,
    bool replaceExisting = false,
  });

  Future<ImportResult> confirm({
    required ImportKind kind,
    String? targetId,
    required String csv,
    required String sha256,
    bool replaceExisting = false,
  });
}

class DioDataImportApi implements DataImportApi {
  DioDataImportApi(this._dio);

  final Dio _dio;

  static final RegExp _uuid = RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
  );

  @override
  Future<List<ImportTarget>> targets(ImportKind kind) async {
    switch (kind) {
      case ImportKind.teams:
        return const <ImportTarget>[];
      case ImportKind.fields:
        final response = await _dio.get<List<dynamic>>('/v1/venues');
        return (response.data ?? const <dynamic>[])
            .map((e) => Map<String, dynamic>.from(e as Map))
            .where((json) => json['active'] == true && json['id'] != null)
            .map((json) => ImportTarget(id: json['id'].toString(), name: (json['name'] ?? '').toString()))
            .toList();
      case ImportKind.preferences:
        // The backend caps the page size at 100 competitions.
        final response = await _dio.get<Map<String, dynamic>>(
          '/competitions',
          queryParameters: const {'page': 0, 'size': 100},
        );
        final content = (response.data?['content'] as List?) ?? const <dynamic>[];
        return content
            .map((e) => Map<String, dynamic>.from(e as Map))
            .where((json) => json['id'] != null && _isOpenCompetition(json['status']))
            .map((json) => ImportTarget(id: json['id'].toString(), name: (json['name'] ?? '').toString()))
            .toList();
    }
  }

  @override
  Future<ImportPreview> preview({
    required ImportKind kind,
    String? targetId,
    required String csv,
    bool replaceExisting = false,
  }) async {
    final json = await _post(
      '${_base(kind, targetId)}/preview',
      csv,
      {if (kind.supportsReplace) 'replaceExisting': replaceExisting},
    );
    return ImportPreview.fromJson(json);
  }

  @override
  Future<ImportResult> confirm({
    required ImportKind kind,
    String? targetId,
    required String csv,
    required String sha256,
    bool replaceExisting = false,
  }) async {
    final json = await _post(
      '${_base(kind, targetId)}/confirm',
      csv,
      {'sha256': sha256, if (kind.supportsReplace) 'replaceExisting': replaceExisting},
    );
    return ImportResult.fromJson(json);
  }

  bool _isOpenCompetition(Object? status) {
    final text = status?.toString().toUpperCase();
    return text == null || text == 'DRAFT' || text == 'ACTIVE';
  }

  /// The CSV is sent as text so that a retry after a token refresh can resend the same body.
  Future<Map<String, dynamic>> _post(String path, String csv, Map<String, dynamic> query) async {
    final response = await _dio.post<Map<String, dynamic>>(
      path,
      data: csv,
      queryParameters: query,
      options: Options(contentType: 'text/csv; charset=utf-8'),
    );
    return response.data ?? const <String, dynamic>{};
  }

  String _base(ImportKind kind, String? targetId) {
    switch (kind) {
      case ImportKind.teams:
        return '/v1/teams/imports/csv';
      case ImportKind.fields:
        return '/v1/venues/${_id(targetId)}/fields/imports/csv';
      case ImportKind.preferences:
        return '/v1/competitions/${_id(targetId)}/team-preferences/imports/csv';
    }
  }

  /// Rejects anything that is not a UUID so a bad id can never alter the request path.
  String _id(String? id) {
    if (id == null || !_uuid.hasMatch(id)) {
      throw ArgumentError('Identificador de destino no válido');
    }
    return id;
  }
}
