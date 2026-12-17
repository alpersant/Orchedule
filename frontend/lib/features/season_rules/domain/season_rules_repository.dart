import 'season_rules.dart';

abstract interface class SeasonRulesRepository {
  Future<RulesOverview> overview(String seasonId);

  Future<void> saveDefaults(String seasonId, {required int restHours, required int matchesPerWeek});

  Future<void> saveTeamRule(
    String seasonId,
    String teamId, {
    required int restHours,
    required int matchesPerWeek,
  });

  Future<void> removeTeamRule(String seasonId, String teamId);
}
