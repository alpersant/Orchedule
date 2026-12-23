/// Longest minimum rest accepted between two games of a team (14 days). Keep in sync with the backend.
const int kMaxRestHours = 336;

/// Highest weekly game limit accepted for a team. Keep in sync with the backend.
const int kMaxMatchesPerWeek = 7;

/// Effective rule of one participant of the season.
class TeamRuleEntry {
  const TeamRuleEntry({
    required this.teamId,
    required this.teamName,
    required this.minRestHours,
    required this.maxMatchesPerWeek,
    required this.overridden,
  });

  factory TeamRuleEntry.fromJson(Map<String, dynamic> json) => TeamRuleEntry(
        teamId: json['teamId'] as String,
        teamName: json['teamName'] as String? ?? 'Equipo sin nombre',
        minRestHours: (json['minRestHours'] as num).toInt(),
        maxMatchesPerWeek: (json['maxMatchesPerWeek'] as num).toInt(),
        overridden: json['overridden'] as bool? ?? false,
      );

  final String teamId;
  final String teamName;
  final int minRestHours;
  final int maxMatchesPerWeek;

  /// True when the team has its own exception instead of following the season defaults.
  final bool overridden;
}

/// Season defaults plus the effective rule of every participant.
class RulesOverview {
  const RulesOverview({
    required this.seasonId,
    required this.defaultMinRestHours,
    required this.defaultMaxMatchesPerWeek,
    required this.canManage,
    required this.teams,
  });

  factory RulesOverview.fromJson(Map<String, dynamic> json) => RulesOverview(
        seasonId: json['seasonId'] as String,
        defaultMinRestHours: (json['defaultMinRestHours'] as num).toInt(),
        defaultMaxMatchesPerWeek: (json['defaultMaxMatchesPerWeek'] as num).toInt(),
        canManage: json['canManage'] as bool? ?? false,
        teams: [
          for (final item in (json['teams'] as List<dynamic>? ?? const []))
            TeamRuleEntry.fromJson(Map<String, dynamic>.from(item as Map)),
        ],
      );

  final String seasonId;
  final int defaultMinRestHours;
  final int defaultMaxMatchesPerWeek;

  /// Whether the current user may change the rules (organizers and admins).
  final bool canManage;
  final List<TeamRuleEntry> teams;

  int get exceptions => teams.where((team) => team.overridden).length;
}

/// Validates a whole-number field; returns a user-facing message or null when it is valid.
String? validateRule(String? text, {required int min, required int max}) {
  final value = int.tryParse((text ?? '').trim());

  if (value == null || value < min || value > max) {
    return 'Introduce un número entre $min y $max.';
  }

  return null;
}

String? validateRestHours(String? text) => validateRule(text, min: 0, max: kMaxRestHours);

String? validateMatchesPerWeek(String? text) =>
    validateRule(text, min: 1, max: kMaxMatchesPerWeek);

/// Describes a rule in one line, for lists.
String describeRule(int restHours, int matchesPerWeek) =>
    'Descanso $restHours h · máx. $matchesPerWeek por semana';
