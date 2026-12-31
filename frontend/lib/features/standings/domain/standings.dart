/// Clasificación de una temporada tal como la devuelve
/// `GET /api/v1/seasons/{seasonId}/standings`.
class Standings {
  const Standings({
    required this.profileName,
    required this.scoreLabel,
    required this.drawsAllowed,
    required this.gamesTotal,
    required this.gamesWithResult,
    required this.rows,
  });

  /// Nombre del perfil de deporte de la competición (por ejemplo, Fútbol).
  final String profileName;

  /// Cómo se llama el marcador en este deporte (goles, puntos, sets...).
  final String scoreLabel;
  final bool drawsAllowed;
  final int gamesTotal;
  final int gamesWithResult;
  final List<StandingRow> rows;

  bool get hasResults => gamesWithResult > 0;
  bool get hasTies => rows.any((row) => row.tied);

  factory Standings.fromJson(Map<String, dynamic> json) {
    final profile = json['profile'];
    final profileName =
        json['profileName'] ?? (profile is Map ? profile['name'] : profile);
    final rawRows = json['rows'] ?? json['table'];
    return Standings(
      profileName: (profileName ?? '').toString(),
      scoreLabel:
          (json['scoreLabel'] ?? json['scoreName'] ?? 'Marcador').toString(),
      drawsAllowed: json['drawsAllowed'] == true,
      gamesTotal: (json['gamesTotal'] as num?)?.toInt() ?? 0,
      gamesWithResult: (json['gamesWithResult'] as num?)?.toInt() ?? 0,
      rows: rawRows is List
          ? rawRows
              .map((row) =>
                  StandingRow.fromJson(Map<String, dynamic>.from(row as Map)))
              .toList(growable: false)
          : const <StandingRow>[],
    );
  }
}

/// Una fila de la tabla.
class StandingRow {
  const StandingRow({
    required this.teamId,
    required this.teamName,
    required this.rank,
    required this.played,
    required this.won,
    required this.drawn,
    required this.lost,
    required this.scoreFor,
    required this.scoreAgainst,
    required this.scoreDifference,
    required this.points,
    required this.tied,
  });

  final String teamId;
  final String teamName;
  final int rank;
  final int played;
  final int won;
  final int drawn;
  final int lost;
  final int scoreFor;
  final int scoreAgainst;
  final int scoreDifference;
  final int points;

  /// El equipo empata en todos los criterios con otro y comparten puesto.
  final bool tied;

  factory StandingRow.fromJson(Map<String, dynamic> json) {
    int? number(List<String> keys) {
      for (final key in keys) {
        final value = json[key];
        if (value is num) return value.toInt();
      }
      return null;
    }

    final scoreFor = number(['scoreFor', 'goalsFor', 'pointsFor']) ?? 0;
    final scoreAgainst =
        number(['scoreAgainst', 'goalsAgainst', 'pointsAgainst']) ?? 0;
    return StandingRow(
      teamId: (json['teamId'] ?? '').toString(),
      teamName: (json['teamName'] ?? json['name'] ?? '').toString(),
      rank: number(['rank', 'position']) ?? 0,
      played: number(['played', 'gamesPlayed', 'games']) ?? 0,
      won: number(['won', 'wins']) ?? 0,
      drawn: number(['drawn', 'draws']) ?? 0,
      lost: number(['lost', 'losses']) ?? 0,
      scoreFor: scoreFor,
      scoreAgainst: scoreAgainst,
      scoreDifference:
          number(['scoreDifference', 'difference']) ?? scoreFor - scoreAgainst,
      points: number(['points']) ?? 0,
      tied: json['tied'] == true,
    );
  }
}
