import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../domain/preference_draft.dart';

final teamPreferencesApiProvider = Provider<TeamPreferencesApi>((ref) {
  return TeamPreferencesApi(ref.watch(dioProvider));
});

/// What the editor needs: the competition and the options the team can rate, with the saved answers.
class PreferenceBundle {
  const PreferenceBundle({
    required this.competitionName,
    required this.days,
    required this.hours,
    required this.draft,
  });

  final String competitionName;
  final List<String> days;
  final List<String> hours;
  final PreferenceDraft draft;
}

const List<String> _weekOrder = [
  'MONDAY',
  'TUESDAY',
  'WEDNESDAY',
  'THURSDAY',
  'FRIDAY',
  'SATURDAY',
  'SUNDAY',
];

/// Hours the team module can store. The competition names them `H18`, the team module `H18_00`.
const List<String> kMatchHours = ['H09_00', 'H10_00', 'H11_00', 'H12_00', 'H13_00', 'H14_00', 'H15_00', 'H16_00', 'H17_00', 'H18_00', 'H19_00', 'H20_00', 'H21_00', 'H22_00'];

String matchHourOf(String competitionHour) =>
    competitionHour.contains('_') ? competitionHour : '${competitionHour}_00';

String matchHourLabel(String hour) => '${hour.substring(1, 3)}:${hour.substring(4, 6)}';

class TeamPreferencesApi {
  TeamPreferencesApi(this.dio);

  final Dio dio;

  Future<Map<String, dynamic>> competition(String competitionId) async {
    final response = await dio.get<Map<String, dynamic>>(
      '/competitions/${Uri.encodeComponent(competitionId)}',
    );
    return response.data!;
  }

  /// The saved preferences, or null when the team has none yet in this competition.
  Future<Map<String, dynamic>?> preference(String teamId, String competitionId) async {
    try {
      final response = await dio.get<Map<String, dynamic>>(
        '/teams/${Uri.encodeComponent(teamId)}/preferences',
        queryParameters: {'competitionId': competitionId},
      );
      return response.data;
    } on DioException catch (error) {
      if (error.response?.statusCode == 404) {
        return null;
      }
      rethrow;
    }
  }

  Future<void> save(String teamId, Map<String, dynamic> body) async {
    await dio.put<dynamic>('/teams/${Uri.encodeComponent(teamId)}/preferences', data: body);
  }

  static String message(Object error) {
    if (error is DioException) {
      final status = error.response?.statusCode;
      if (status == 401 || status == 403) {
        return 'No tienes permiso para cambiar estas preferencias.';
      }
      final body = error.response?.data;
      if (body is Map && body['message'] is String) {
        return body['message'] as String;
      }
    }
    return 'No se pudo guardar. Inténtalo de nuevo.';
  }
}

final preferenceBundleProvider = FutureProvider.autoDispose
    .family<PreferenceBundle, ({String teamId, String competitionId})>((ref, key) async {
  final api = ref.watch(teamPreferencesApiProvider);
  final competition = await api.competition(key.competitionId);
  final saved = await api.preference(key.teamId, key.competitionId);

  final offeredDays = {for (final d in (competition['defaultDays'] as List? ?? const [])) d.toString()};
  final offeredHours = {
    for (final h in (competition['defaultHours'] as List? ?? const [])) matchHourOf(h.toString()),
  };

  final days = _weekOrder.where(offeredDays.contains).toList(growable: false);
  final hours = kMatchHours.where(offeredHours.contains).toList(growable: false);

  Map<String, String> priorities(Object? rows, String keyName) => {
        for (final row in (rows as List? ?? const []))
          (row as Map)[keyName].toString(): row['priority'].toString(),
      };

  final draft = saved == null
      ? PreferenceDraft.fresh(days: days, hours: hours)
      : PreferenceDraft.fromSaved(
          days: days,
          hours: hours,
          dayPriorities: priorities(saved['dayPreferences'], 'day'),
          hourPriorities: priorities(saved['timePreferences'], 'hour'),
          excludedDay: saved['excludedDay']?.toString(),
          excludedHour: saved['excludedHour']?.toString(),
        );

  return PreferenceBundle(
    competitionName: competition['name']?.toString() ?? '',
    days: days,
    hours: hours,
    draft: draft,
  );
});
