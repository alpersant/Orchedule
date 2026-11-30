import 'package:orchedule_app/features/audit/data/audit_api.dart';
import 'package:orchedule_app/features/audit/domain/audit_report.dart';

const String seasonA = '11111111-1111-4111-8111-111111111111';

/// Informe de ejemplo con una regla incumplida y dos equipos con puntuaciones distintas.
AuditReport sampleReport({String seasonId = seasonA, bool includesDraft = false}) {
  return AuditReport(
    seasonId: seasonId,
    generatedAt: DateTime.utc(2035, 2, 1, 10),
    zoneId: 'Europe/Madrid',
    includesDraft: includesDraft,
    evaluatedGames: 8,
    pendingGames: 2,
    compliant: false,
    rules: const [
      AuditRuleResult(
        code: 'REST_PERIOD',
        status: AuditRuleStatus.fail,
        checked: 6,
        violationCount: 3,
        violations: [
          AuditViolation(
            message: 'Equipo B: 10 h de descanso antes de la jornada 2 (mínimo 48 h).',
            roundNumber: 2,
          ),
        ],
        notes: [],
      ),
      AuditRuleResult(
        code: 'FIELD_OVERLAP',
        status: AuditRuleStatus.pass,
        checked: 7,
        violationCount: 0,
        violations: [],
        notes: [],
      ),
      AuditRuleResult(
        code: 'REPETITION_LIMIT',
        status: AuditRuleStatus.notApplicable,
        checked: 0,
        violationCount: 0,
        violations: [],
        notes: [],
      ),
    ],
    league: const LeagueFairness(
      teamsEvaluated: 2,
      rating: FairnessRating.acceptable,
      meanScore: 76.8,
      minScore: 62,
      maxScore: 91.5,
      gap: 29.5,
      standardDeviation: 14.8,
    ),
    teams: const [
      TeamFairness(
        teamId: 'a',
        teamName: 'Equipo A',
        games: 4,
        gamesByDay: {'TUESDAY': 2, 'WEDNESDAY': 2},
        gamesByHour: {'19:00': 2, '20:00': 2},
        maxDayStreak: 1,
        maxHourStreak: 2,
        streakViolations: 0,
        dayEvenness: 1,
        hourEvenness: 1,
        firstOptionShare: 1,
        score: 91.5,
      ),
      TeamFairness(
        teamId: 'b',
        teamName: 'Equipo B',
        games: 4,
        gamesByDay: {'TUESDAY': 4},
        gamesByHour: {'19:00': 4},
        maxDayStreak: 4,
        maxHourStreak: 4,
        streakViolations: 2,
        dayEvenness: 0,
        hourEvenness: 0,
        score: 62,
      ),
    ],
  );
}

/// Contrato JSON tal y como lo devuelve el backend.
Map<String, dynamic> sampleJson() => {
      'seasonId': seasonA,
      'generatedAt': '2035-02-01T10:00:00Z',
      'zoneId': 'Europe/Madrid',
      'includesDraft': false,
      'evaluatedGames': 4,
      'pendingGames': 1,
      'compliant': true,
      'rules': [
        {
          'code': 'REST_PERIOD',
          'status': 'PASS',
          'checked': 3,
          'violationCount': 0,
          'violations': <dynamic>[],
          'notes': <dynamic>[],
        },
        {
          'code': 'PREFERENCE_COMPLIANCE',
          'status': 'FAIL',
          'checked': 4,
          'violationCount': 60,
          'violations': [
            {'teamId': 't1', 'gameId': 'g1', 'roundNumber': 2, 'message': 'fuera de preferencias'},
          ],
          'notes': ['1 equipo(s) sin preferencias válidas: no se han podido evaluar.'],
        },
        {'code': 'ALGO_NUEVO', 'status': 'ESTADO_FUTURO', 'checked': 0, 'violationCount': 0},
      ],
      'league': {
        'teamsEvaluated': 1,
        'meanScore': 88.4,
        'minScore': 88.4,
        'maxScore': 88.4,
        'gap': 0.0,
        'standardDeviation': 0.0,
        'rating': 'EXCELLENT',
      },
      'teams': [
        {
          'teamId': 't1',
          'teamName': 'Equipo 1',
          'games': 2,
          'gamesByDay': {'TUESDAY': 1, 'WEDNESDAY': 1},
          'gamesByHour': {'19:00': 2},
          'maxDayStreak': 1,
          'maxHourStreak': 2,
          'streakViolations': 0,
          'dayEvenness': 1.0,
          'hourEvenness': 1,
          'firstOptionShare': null,
          'score': 88.4,
        },
        {
          'teamId': 't2',
          'teamName': 'Equipo sin partidos',
          'games': 0,
          'gamesByDay': <String, dynamic>{},
          'gamesByHour': <String, dynamic>{},
          'maxDayStreak': 0,
          'maxHourStreak': 0,
          'streakViolations': 0,
          'dayEvenness': 1.0,
          'hourEvenness': 1.0,
          'firstOptionShare': null,
          'score': null,
        },
      ],
    };

/// Repositorio falso que registra las llamadas y delega la respuesta en un manejador.
class FakeAuditRepository implements AuditRepository {
  FakeAuditRepository(this._handler);

  final Future<AuditReport> Function(String seasonId, bool includeDraft) _handler;
  final List<({String seasonId, bool includeDraft})> calls = [];

  @override
  Future<AuditReport> report(String seasonId, {bool includeDraft = false}) {
    calls.add((seasonId: seasonId, includeDraft: includeDraft));
    return _handler(seasonId, includeDraft);
  }
}
