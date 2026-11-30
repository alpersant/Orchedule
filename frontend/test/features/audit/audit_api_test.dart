import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orchedule_app/features/audit/data/audit_api.dart';

DioException _dioError({int? status, Object? data, DioExceptionType type = DioExceptionType.badResponse}) {
  final options = RequestOptions(path: '/x');
  return DioException(
    requestOptions: options,
    type: type,
    response: status == null ? null : Response<dynamic>(requestOptions: options, statusCode: status, data: data),
  );
}

void main() {
  group('AuditApi.path', () {
    test('codifica el identificador para evitar inyectar segmentos de ruta', () {
      expect(AuditApi.path('abc'), '/v1/planning/seasons/abc/audit');
      expect(AuditApi.path('../admin'), '/v1/planning/seasons/..%2Fadmin/audit');
    });
  });

  group('AuditApi.message', () {
    test('traduce los códigos HTTP a mensajes comprensibles', () {
      expect(AuditApi.message(_dioError(status: 401)), contains('sesión'));
      expect(AuditApi.message(_dioError(status: 403)), contains('administradores y organizadores'));
    });

    test('un 404 usa el mensaje del servidor si existe y uno genérico si no', () {
      expect(
        AuditApi.message(_dioError(status: 404, data: {'message': 'La temporada no tiene un calendario generado'})),
        'La temporada no tiene un calendario generado',
      );
      expect(AuditApi.message(_dioError(status: 404)), contains('calendario'));
    });

    test('distingue la falta de conexión y los tiempos de espera', () {
      expect(AuditApi.message(_dioError(type: DioExceptionType.connectionError)), contains('contactar'));
      expect(AuditApi.message(_dioError(type: DioExceptionType.receiveTimeout)), contains('tarda demasiado'));
      expect(AuditApi.message(TimeoutException('x')), contains('tarda demasiado'));
    });

    test('un formato inesperado no filtra detalles internos', () {
      final text = AuditApi.message(const FormatException('Campo "secreto" ausente'));

      expect(text, isNot(contains('secreto')));
      expect(text, contains('formato'));
    });

    test('cualquier otro error devuelve un mensaje genérico', () {
      expect(AuditApi.message(StateError('boom')), contains('No se pudo cargar'));
    });
  });
}
