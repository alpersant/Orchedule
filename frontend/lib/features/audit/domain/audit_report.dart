/// Modelo de la auditoría de una temporada. Refleja el contrato de
/// `GET /api/v1/planning/seasons/{seasonId}/audit` (ver docs/audit/fairness-audit.md).
///
/// El parseo es defensivo: los campos obligatorios ausentes lanzan [FormatException]
/// y los valores de enumeración desconocidos caen en un valor neutro.
library;

enum AuditRuleStatus {
  pass,
  fail,
  notApplicable;

  static AuditRuleStatus parse(Object? raw) => switch (raw) {
        'PASS' => AuditRuleStatus.pass,
        'FAIL' => AuditRuleStatus.fail,
        _ => AuditRuleStatus.notApplicable,
      };
}

enum FairnessRating {
  excellent,
  good,
  acceptable,
  needsAttention,
  notAvailable;

  static FairnessRating parse(Object? raw) => switch (raw) {
        'EXCELLENT' => FairnessRating.excellent,
        'GOOD' => FairnessRating.good,
        'ACCEPTABLE' => FairnessRating.acceptable,
        'NEEDS_ATTENTION' => FairnessRating.needsAttention,
        _ => FairnessRating.notAvailable,
      };
}

class AuditViolation {
  const AuditViolation({
    required this.message,
    this.teamId,
    this.gameId,
    this.roundNumber,
  });

  final String message;
  final String? teamId;
  final String? gameId;
  final int? roundNumber;

  factory AuditViolation.fromJson(Map<String, dynamic> json) => AuditViolation(
        message: _string(json, 'message'),
        teamId: _stringOrNull(json, 'teamId'),
        gameId: _stringOrNull(json, 'gameId'),
        roundNumber: _intOrNull(json, 'roundNumber'),
      );
}

class AuditRuleResult {
  const AuditRuleResult({
    required this.code,
    required this.status,
    required this.checked,
    required this.violationCount,
    required this.violations,
    required this.notes,
  });

  final String code;
  final AuditRuleStatus status;
  final int checked;

  /// Total real de incumplimientos; [violations] puede contener solo los primeros.
  final int violationCount;
  final List<AuditViolation> violations;
  final List<String> notes;

  int get hiddenViolations {
    final hidden = violationCount - violations.length;
    return hidden > 0 ? hidden : 0;
  }

  factory AuditRuleResult.fromJson(Map<String, dynamic> json) => AuditRuleResult(
        code: _string(json, 'code'),
        status: AuditRuleStatus.parse(json['status']),
        checked: _int(json, 'checked'),
        violationCount: _int(json, 'violationCount'),
        violations: _objects(json, 'violations').map(AuditViolation.fromJson).toList(growable: false),
        notes: _strings(json, 'notes'),
      );
}

class TeamFairness {
  const TeamFairness({
    required this.teamId,
    required this.teamName,
    required this.games,
    required this.gamesByDay,
    required this.gamesByHour,
    required this.maxDayStreak,
    required this.maxHourStreak,
    required this.streakViolations,
    required this.dayEvenness,
    required this.hourEvenness,
    this.firstOptionShare,
    this.score,
  });

  final String teamId;
  final String teamName;
  final int games;

  /// Claves `MONDAY`…`SUNDAY` tal y como las envía el servidor.
  final Map<String, int> gamesByDay;

  /// Claves `HH:mm`.
  final Map<String, int> gamesByHour;
  final int maxDayStreak;
  final int maxHourStreak;
  final int streakViolations;
  final double dayEvenness;
  final double hourEvenness;

  /// Nulo si el equipo no tiene preferencias válidas.
  final double? firstOptionShare;

  /// Nula si el equipo todavía no tiene partidos evaluados.
  final double? score;

  factory TeamFairness.fromJson(Map<String, dynamic> json) => TeamFairness(
        teamId: _string(json, 'teamId'),
        teamName: _string(json, 'teamName'),
        games: _int(json, 'games'),
        gamesByDay: _counts(json, 'gamesByDay'),
        gamesByHour: _counts(json, 'gamesByHour'),
        maxDayStreak: _int(json, 'maxDayStreak'),
        maxHourStreak: _int(json, 'maxHourStreak'),
        streakViolations: _int(json, 'streakViolations'),
        dayEvenness: _double(json, 'dayEvenness'),
        hourEvenness: _double(json, 'hourEvenness'),
        firstOptionShare: _doubleOrNull(json, 'firstOptionShare'),
        score: _doubleOrNull(json, 'score'),
      );
}

class LeagueFairness {
  const LeagueFairness({
    required this.teamsEvaluated,
    required this.rating,
    this.meanScore,
    this.minScore,
    this.maxScore,
    this.gap,
    this.standardDeviation,
  });

  final int teamsEvaluated;
  final FairnessRating rating;
  final double? meanScore;
  final double? minScore;
  final double? maxScore;
  final double? gap;
  final double? standardDeviation;

  factory LeagueFairness.fromJson(Map<String, dynamic> json) => LeagueFairness(
        teamsEvaluated: _int(json, 'teamsEvaluated'),
        rating: FairnessRating.parse(json['rating']),
        meanScore: _doubleOrNull(json, 'meanScore'),
        minScore: _doubleOrNull(json, 'minScore'),
        maxScore: _doubleOrNull(json, 'maxScore'),
        gap: _doubleOrNull(json, 'gap'),
        standardDeviation: _doubleOrNull(json, 'standardDeviation'),
      );
}

class AuditReport {
  const AuditReport({
    required this.seasonId,
    required this.generatedAt,
    required this.zoneId,
    required this.includesDraft,
    required this.evaluatedGames,
    required this.pendingGames,
    required this.compliant,
    required this.rules,
    required this.league,
    required this.teams,
  });

  final String seasonId;
  final DateTime generatedAt;
  final String zoneId;
  final bool includesDraft;
  final int evaluatedGames;
  final int pendingGames;
  final bool compliant;
  final List<AuditRuleResult> rules;
  final LeagueFairness league;
  final List<TeamFairness> teams;

  int get failingRules => rules.where((r) => r.status == AuditRuleStatus.fail).length;

  /// Equipos peor tratados primero; los que aún no tienen puntuación van al final.
  List<TeamFairness> get teamsWorstFirst {
    final sorted = [...teams];
    sorted.sort((a, b) {
      final aScore = a.score;
      final bScore = b.score;
      if (aScore == null && bScore == null) return a.teamName.compareTo(b.teamName);
      if (aScore == null) return 1;
      if (bScore == null) return -1;
      final byScore = aScore.compareTo(bScore);
      return byScore != 0 ? byScore : a.teamName.compareTo(b.teamName);
    });
    return sorted;
  }

  factory AuditReport.fromJson(Map<String, dynamic> json) {
    final league = json['league'];
    if (league is! Map<String, dynamic>) {
      throw const FormatException('Falta el resumen de la liga');
    }
    return AuditReport(
      seasonId: _string(json, 'seasonId'),
      generatedAt: _dateTime(json, 'generatedAt'),
      zoneId: _string(json, 'zoneId'),
      includesDraft: _bool(json, 'includesDraft'),
      evaluatedGames: _int(json, 'evaluatedGames'),
      pendingGames: _int(json, 'pendingGames'),
      compliant: _bool(json, 'compliant'),
      rules: _objects(json, 'rules').map(AuditRuleResult.fromJson).toList(growable: false),
      league: LeagueFairness.fromJson(league),
      teams: _objects(json, 'teams').map(TeamFairness.fromJson).toList(growable: false),
    );
  }
}

String _string(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is String) return value;
  throw FormatException('Campo "$key" ausente o no válido');
}

String? _stringOrNull(Map<String, dynamic> json, String key) {
  final value = json[key];
  return value is String ? value : null;
}

int _int(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is num) return value.toInt();
  throw FormatException('Campo "$key" ausente o no válido');
}

int? _intOrNull(Map<String, dynamic> json, String key) {
  final value = json[key];
  return value is num ? value.toInt() : null;
}

double _double(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is num) return value.toDouble();
  throw FormatException('Campo "$key" ausente o no válido');
}

double? _doubleOrNull(Map<String, dynamic> json, String key) {
  final value = json[key];
  return value is num ? value.toDouble() : null;
}

bool _bool(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is bool) return value;
  throw FormatException('Campo "$key" ausente o no válido');
}

DateTime _dateTime(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is String) {
    final parsed = DateTime.tryParse(value);
    if (parsed != null) return parsed;
  }
  throw FormatException('Campo "$key" ausente o no válido');
}

List<Map<String, dynamic>> _objects(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value == null) return const [];
  if (value is! List) throw FormatException('Campo "$key" no es una lista');
  return value.map((item) {
    if (item is Map<String, dynamic>) return item;
    throw FormatException('Elemento no válido en "$key"');
  }).toList(growable: false);
}

List<String> _strings(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is! List) return const [];
  return value.whereType<String>().toList(growable: false);
}

Map<String, int> _counts(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is! Map) return const {};
  final result = <String, int>{};
  value.forEach((k, v) {
    if (k is String && v is num) result[k] = v.toInt();
  });
  return result;
}
