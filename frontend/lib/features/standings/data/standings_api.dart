import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../domain/standings.dart';

final standingsApiProvider =
    Provider<StandingsApi>((ref) => StandingsApi(ref.watch(dioProvider)));

class StandingsApi {
  StandingsApi(this.dio);

  final Dio dio;

  Future<Standings> standings(String seasonId) async {
    final response = await dio.get<Map<String, dynamic>>(
      '/v1/seasons/${Uri.encodeComponent(seasonId)}/standings',
    );
    final data = response.data;
    if (data == null) throw const FormatException('Respuesta vacía');
    return Standings.fromJson(data);
  }

  /// Mensaje legible para el usuario; prefiere el que envía el servidor.
  static String message(Object error) {
    if (error is DioException) {
      final status = error.response?.statusCode;
      final body = error.response?.data;
      if (body is Map) {
        final detail = body['message'] ?? body['detail'];
        if (detail is String && detail.isNotEmpty) return detail;
      }
      if (status == 401) return 'Tu sesión ha caducado. Inicia sesión de nuevo.';
      if (status == 403) return 'No tienes permiso para ver esta clasificación.';
      if (status == 404) return 'No se encuentra la temporada.';
      if (error.response == null) {
        return 'No se pudo contactar con el servidor. Comprueba la conexión.';
      }
    }
    return 'No se pudo cargar la clasificación. Actualiza e inténtalo de nuevo.';
  }
}
