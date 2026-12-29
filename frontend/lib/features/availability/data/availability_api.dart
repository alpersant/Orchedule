import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../domain/affected_game.dart';
import '../domain/availability_block.dart';

final availabilityApiProvider = Provider<AvailabilityApi>((ref) => AvailabilityApi(ref.watch(dioProvider)));

/// Client of `/api/v1/availability`: blocks of dates for teams and venues.
class AvailabilityApi {
  AvailabilityApi(this._dio);

  final Dio _dio;

  static const String _path = '/v1/availability';

  /// Every rule, or only those of one team or venue when both [scope] and [referenceId] are given.
  Future<List<AvailabilityBlock>> list({BlockScope? scope, String? referenceId}) async {
    final filtered = scope != null && referenceId != null;
    final response = await _dio.get<List<dynamic>>(
      _path,
      queryParameters: filtered ? {'scope': scope.wire, 'referenceId': referenceId} : null,
    );

    return (response.data ?? const [])
        .map((item) => AvailabilityBlock.fromJson(Map<String, dynamic>.from(item as Map)))
        .toList();
  }

  Future<AvailabilityBlock> create({
    required BlockScope scope,
    required String referenceId,
    required DateTime startAt,
    required DateTime endAt,
    String? reason,
  }) async {
    final response = await _dio.post<Map<String, dynamic>>(
      _path,
      data: AvailabilityBlock.body(
        scope: scope,
        referenceId: referenceId,
        startAt: startAt,
        endAt: endAt,
        reason: reason,
      ),
    );

    return AvailabilityBlock.fromJson(response.data!);
  }

  Future<AvailabilityBlock> update({
    required String id,
    required BlockScope scope,
    required String referenceId,
    required DateTime startAt,
    required DateTime endAt,
    required bool active,
    String? reason,
  }) async {
    final response = await _dio.put<Map<String, dynamic>>(
      '$_path/$id',
      data: AvailabilityBlock.body(
        scope: scope,
        referenceId: referenceId,
        startAt: startAt,
        endAt: endAt,
        reason: reason,
        active: active,
      ),
    );

    return AvailabilityBlock.fromJson(response.data!);
  }

  Future<AvailabilityBlock> activate(String id) async {
    final response = await _dio.patch<Map<String, dynamic>>('$_path/$id/activate');

    return AvailabilityBlock.fromJson(response.data!);
  }

  Future<AvailabilityBlock> deactivate(String id) async {
    final response = await _dio.patch<Map<String, dynamic>>('$_path/$id/deactivate');

    return AvailabilityBlock.fromJson(response.data!);
  }

  /// Games already placed that fall inside the period, before a block is saved.
  Future<List<AffectedGame>> impact({
    required BlockScope scope,
    required String referenceId,
    required DateTime startAt,
    required DateTime endAt,
  }) async {
    final response = await _dio.get<List<dynamic>>(
      '$_path/impact',
      queryParameters: {
        'scope': scope.wire,
        'referenceId': referenceId,
        'startAt': startAt.toUtc().toIso8601String(),
        'endAt': endAt.toUtc().toIso8601String(),
      },
    );

    return (response.data ?? const [])
        .map((item) => AffectedGame.fromJson(Map<String, dynamic>.from(item as Map)))
        .toList();
  }

  /// Message for the user. The server answers in English, so the known messages are translated.
  static String message(Object error) {
    if (error is DioException) {
      final body = error.response?.data;
      final text = body is Map ? (body['message'] ?? body['detail']) : null;

      if (text is String) {
        return _translate(text);
      }
      if (error.response?.statusCode == 401 || error.response?.statusCode == 403) {
        return 'No tienes permisos para esta operación.';
      }
      if (error.response?.statusCode == 404) {
        return 'El bloqueo ya no existe. Actualiza la lista.';
      }
    }

    return 'No se pudo completar la operación. Actualiza para comprobar el estado.';
  }

  static String _translate(String text) {
    if (text.startsWith('An overlapping')) {
      return 'Ya hay un bloqueo activo que se solapa con esas fechas.';
    }
    if (text.startsWith('End date must be after')) {
      return 'El fin debe ser posterior al inicio.';
    }
    if (text.startsWith('Reason must not exceed')) {
      return 'El motivo no puede superar los 255 caracteres.';
    }
    if (text.startsWith('Availability is already')) {
      return 'El bloqueo ya estaba en ese estado. Actualiza la lista.';
    }

    return text;
  }
}
