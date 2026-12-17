import 'package:dio/dio.dart';

import '../domain/season_rules.dart';
import '../domain/season_rules_repository.dart';

class SeasonRulesApi implements SeasonRulesRepository {
  SeasonRulesApi(this._dio);

  final Dio _dio;

  String _base(String seasonId) => '/v1/planning/seasons/${Uri.encodeComponent(seasonId)}';

  @override
  Future<RulesOverview> overview(String seasonId) async {
    final response = await _dio.get<Map<String, dynamic>>('${_base(seasonId)}/rules/overview');

    return RulesOverview.fromJson(response.data!);
  }

  @override
  Future<void> saveDefaults(
    String seasonId, {
    required int restHours,
    required int matchesPerWeek,
  }) async {
    await _dio.put<dynamic>(
      '${_base(seasonId)}/rules',
      data: {
        'defaultMinRestHours': restHours,
        'defaultMaxMatchesPerWeek': matchesPerWeek,
      },
    );
  }

  @override
  Future<void> saveTeamRule(
    String seasonId,
    String teamId, {
    required int restHours,
    required int matchesPerWeek,
  }) async {
    await _dio.put<dynamic>(
      '${_base(seasonId)}/teams/${Uri.encodeComponent(teamId)}/rules',
      data: {
        'minRestHours': restHours,
        'maxMatchesPerWeek': matchesPerWeek,
      },
    );
  }

  @override
  Future<void> removeTeamRule(String seasonId, String teamId) async {
    await _dio.delete<dynamic>('${_base(seasonId)}/teams/${Uri.encodeComponent(teamId)}/rules');
  }
}
