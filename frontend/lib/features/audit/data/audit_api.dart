import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../domain/audit_report.dart';

/// Contrato de lectura de la auditoría. Permite sustituir el acceso HTTP en los tests.
abstract class AuditRepository {
  Future<AuditReport> report(String seasonId, {bool includeDraft = false});
}

final auditRepositoryProvider = Provider<AuditRepository>((ref) {
  return AuditApi(ref.watch(dioProvider));
});

class AuditApi implements AuditRepository {
  AuditApi(this._dio);

  final Dio _dio;

  // La baseUrl compartida ya termina en /api.
  static String path(String seasonId) => '/v1/planning/seasons/${Uri.encodeComponent(seasonId)}/audit';

  @override
  Future<AuditReport> report(String seasonId, {bool includeDraft = false}) async {
    final response = await _dio.get<Map<String, dynamic>>(
      path(seasonId),
      queryParameters: {'includeDraft': includeDraft},
      options: Options(receiveTimeout: const Duration(seconds: 20)),
    );

    final data = response.data;
    if (data == null) {
      throw const FormatException('Respuesta vacía');
    }

    final report = AuditReport.fromJson(data);
    if (report.seasonId.toLowerCase() != seasonId.toLowerCase()) {
      throw const FormatException('La respuesta no corresponde a la temporada solicitada');
    }
    return report;
  }

  /// Mensaje apto para mostrar al usuario; nunca incluye detalles internos.
  static String message(Object error) {
    if (error is DioException) {
      final status = error.response?.statusCode;
      if (status == 401) return 'La sesión ha caducado. Inicia sesión de nuevo.';
      if (status == 403) {
        return 'Solo administradores y organizadores pueden consultar la auditoría.';
      }
      if (status == 404) {
        final body = error.response?.data;
        if (body is Map && body['message'] is String) return body['message'] as String;
        return 'La temporada no tiene un calendario generado todavía.';
      }
      if (error.type == DioExceptionType.receiveTimeout || error.type == DioExceptionType.connectionTimeout) {
        return 'El servidor tarda demasiado en responder. Inténtalo de nuevo.';
      }
      if (error.response == null) return 'No se pudo contactar con el servidor.';
    }
    if (error is TimeoutException) return 'El servidor tarda demasiado en responder. Inténtalo de nuevo.';
    if (error is FormatException) return 'La respuesta del servidor no tiene el formato esperado.';
    return 'No se pudo cargar la auditoría. Inténtalo de nuevo.';
  }
}
