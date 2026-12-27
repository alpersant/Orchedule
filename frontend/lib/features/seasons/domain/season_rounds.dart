import '../../planning/domain/planning_view.dart';

/// Monday-to-Sunday span of a round, cut to the dates of the season.
({DateTime start, DateTime end}) roundSpan(PlanningView plan, PlanningRound round) {
  final seasonStart = planningDateOnly(plan.start);
  final seasonEnd = planningDateOnly(plan.end);
  final monday = seasonStart
      .subtract(Duration(days: seasonStart.weekday - 1))
      .add(Duration(days: (round.week - 1) * 7));
  final sunday = monday.add(const Duration(days: 6));

  return (
    start: monday.isBefore(seasonStart) ? seasonStart : monday,
    end: sunday.isAfter(seasonEnd) ? seasonEnd : sunday,
  );
}

/// The round the user most likely wants to see: the first that has not ended yet, or the last one.
PlanningRound? pickCurrentRound(PlanningView plan, DateTime now) {
  if (plan.rounds.isEmpty) {
    return null;
  }

  final rounds = [...plan.rounds]..sort((a, b) => a.number.compareTo(b.number));
  final today = DateTime.utc(now.year, now.month, now.day);

  for (final round in rounds) {
    if (!roundSpan(plan, round).end.isBefore(today)) {
      return round;
    }
  }
  return rounds.last;
}

/// Games of one day, in time order. [day] is null for the games that have no schedule yet.
class DayGames {
  const DayGames(this.day, this.games);

  final DateTime? day;
  final List<PlanningGame> games;
}

List<DayGames> groupGamesByDay(Iterable<PlanningGame> games) {
  final scheduled = games.where((g) => g.localStart != null).toList()
    ..sort((a, b) => a.localStart!.compareTo(b.localStart!));
  final pending = games.where((g) => g.localStart == null).toList();

  final groups = <DayGames>[];
  for (final game in scheduled) {
    final start = game.localStart!;
    final day = DateTime(start.year, start.month, start.day);
    if (groups.isNotEmpty && groups.last.day == day) {
      groups.last.games.add(game);
    } else {
      groups.add(DayGames(day, [game]));
    }
  }
  if (pending.isNotEmpty) {
    groups.add(DayGames(null, pending));
  }
  return groups;
}

/// What the schedule gave one team.
class TeamLine {
  const TeamLine({
    required this.id,
    required this.name,
    required this.games,
    required this.first,
    required this.known,
  });

  final String id;
  final String name;
  final int games;
  final int first;

  /// Games whose fit with the team's preferences is known.
  final int known;

  int? get firstPercent => known == 0 ? null : (first * 100 / known).round();
}

List<TeamLine> teamLines(PlanningView plan) {
  final games = <String, int>{};
  final first = <String, int>{};
  final known = <String, int>{};

  void count(String id, String? fit) {
    games[id] = (games[id] ?? 0) + 1;
    if (fit == 'FIRST' || fit == 'SECOND' || fit == 'OUTSIDE') {
      known[id] = (known[id] ?? 0) + 1;
    }
    if (fit == 'FIRST') {
      first[id] = (first[id] ?? 0) + 1;
    }
  }

  for (final game in plan.games.where((g) => g.scheduled)) {
    count(game.homeId, game.homeFit);
    count(game.awayId, game.awayFit);
  }

  return [
    for (final team in plan.participants)
      TeamLine(
        id: team.id,
        name: team.name,
        games: games[team.id] ?? 0,
        first: first[team.id] ?? 0,
        known: known[team.id] ?? 0,
      ),
  ];
}
