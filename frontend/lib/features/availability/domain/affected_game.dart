/// A game already placed that would fall inside a block about to be saved.
class AffectedGame {
  const AffectedGame({
    required this.gameId,
    required this.home,
    required this.away,
    required this.at,
    required this.status,
    this.roundNumber,
    this.seasonName,
    this.field,
    this.venue,
  });

  final String gameId;
  final String home;
  final String away;

  /// Start of the game, in UTC.
  final DateTime at;

  /// DRAFT, CONFIRMED, or LEGACY for a game of the earlier planner.
  final String status;
  final int? roundNumber;
  final String? seasonName;
  final String? field;
  final String? venue;

  String get statusLabel => switch (status) {
        'DRAFT' => 'Borrador',
        'CONFIRMED' => 'Confirmado',
        'LEGACY' => 'Planificación anterior',
        _ => status,
      };

  factory AffectedGame.fromJson(Map<String, dynamic> json) {
    return AffectedGame(
      gameId: json['gameId'].toString(),
      home: json['home']?.toString() ?? '',
      away: json['away']?.toString() ?? '',
      at: DateTime.parse(json['at'].toString()).toUtc(),
      status: json['status']?.toString() ?? '',
      roundNumber: json['roundNumber'] as int?,
      seasonName: json['seasonName'] as String?,
      field: json['field'] as String?,
      venue: json['venue'] as String?,
    );
  }
}
