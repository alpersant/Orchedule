import '../../planning/domain/planning_view.dart';

enum SetupState { done, inProgress, todo }

/// One step of the season preparation, with a short sentence about where it stands.
class OverviewStep {
  const OverviewStep(this.title, this.detail, this.state);

  final String title;
  final String detail;
  final SetupState state;
}

String _count(int value, String one, String many) => '$value ${value == 1 ? one : many}';

/// What the dashboard says about one season, computed from the planning data the app already loads.
class SeasonOverview {
  const SeasonOverview({
    required this.seasonId,
    required this.seasonName,
    required this.configured,
    required this.teams,
    required this.fields,
    required this.rounds,
    required this.roundsWithSchedules,
    required this.roundsConfirmed,
    required this.games,
    required this.scheduled,
    required this.outside,
    required this.confirmed,
    required this.recentAudit,
  });

  final String seasonId;
  final String seasonName;
  final bool configured;
  final int teams;
  final int fields;
  final int rounds;
  final int roundsWithSchedules;
  final int roundsConfirmed;
  final int games;
  final int scheduled;
  final int outside;
  final int confirmed;
  final List<Map<String, dynamic>> recentAudit;

  int get pending => games - scheduled;

  factory SeasonOverview.from(PlanningView plan, List<Map<String, dynamic>> fields) {
    return SeasonOverview(
      seasonId: plan.seasonId,
      seasonName: plan.name,
      configured: plan.configured,
      teams: plan.participants.length,
      fields: fields.length,
      rounds: plan.rounds.length,
      roundsWithSchedules: plan.rounds.where((r) => r.assignedCount > 0).length,
      roundsConfirmed: plan.rounds.where((r) => r.status == 'CONFIRMED').length,
      games: plan.games.length,
      scheduled: plan.games.where((g) => g.scheduled).length,
      outside: plan.games.where((g) => g.outsidePreferences).length,
      confirmed: plan.games.where((g) => g.confirmed).length,
      recentAudit: plan.audit.take(5).toList(growable: false),
    );
  }

  bool get allPublished => rounds > 0 && roundsConfirmed == rounds;

  String get headline {
    if (!configured) {
      return 'Crea el calendario de $seasonName: elige el formato y los equipos.';
    }
    if (allPublished) {
      return 'Todas las jornadas de $seasonName están publicadas.';
    }
    if (scheduled == 0) {
      return 'Aún no hay horarios. Genera el calendario completo o prepara cada jornada.';
    }
    if (pending > 0) {
      return '$scheduled de $games partidos tienen horario; quedan $pending por resolver.';
    }
    return 'Todos los partidos tienen horario. Revisa cada jornada y publícala.';
  }

  String get actionLabel {
    if (!configured) {
      return 'Crear calendario';
    }
    if (allPublished) {
      return 'Ver calendario';
    }
    if (scheduled == 0) {
      return 'Generar horarios';
    }
    if (pending > 0) {
      return 'Resolver pendientes';
    }
    return 'Revisar y publicar';
  }

  List<OverviewStep> get steps => [
        OverviewStep(
          'Equipos',
          configured ? _count(teams, 'equipo en el calendario', 'equipos en el calendario') : 'Se eligen al crear el calendario',
          configured ? SetupState.done : SetupState.todo,
        ),
        OverviewStep(
          'Campos y disponibilidad',
          fields > 0 ? _count(fields, 'campo activo', 'campos activos') : 'Añade instalaciones y campos',
          fields > 0 ? SetupState.done : SetupState.todo,
        ),
        OverviewStep(
          'Calendario de enfrentamientos',
          configured ? _count(rounds, 'jornada', 'jornadas') : 'Crea el calendario de la temporada',
          configured ? SetupState.done : SetupState.todo,
        ),
        OverviewStep(
          'Horarios de los partidos',
          !configured
              ? 'Disponible tras crear el calendario'
              : games > 0 && pending == 0
                  ? 'Todos los partidos tienen horario'
                  : scheduled > 0
                      ? '$scheduled de $games partidos con horario'
                      : 'Aún sin horarios',
          !configured
              ? SetupState.todo
              : games > 0 && pending == 0
                  ? SetupState.done
                  : scheduled > 0
                      ? SetupState.inProgress
                      : SetupState.todo,
        ),
        OverviewStep(
          'Publicación de jornadas',
          allPublished
              ? 'Todas las jornadas publicadas'
              : roundsConfirmed > 0
                  ? '$roundsConfirmed de $rounds jornadas publicadas'
                  : 'Ninguna jornada publicada',
          allPublished
              ? SetupState.done
              : roundsConfirmed > 0
                  ? SetupState.inProgress
                  : SetupState.todo,
        ),
      ];

  int get stepsDone => steps.where((s) => s.state == SetupState.done).length;
}
