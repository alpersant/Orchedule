import 'planning_view.dart';

/// Quick consistency check of the games of one round, computed from the data already on screen.
///
/// It looks for the same field or the same team used twice at the same time. It does not replace the server
/// rules: it only tells the organizer what the loaded schedule contains.
class ScheduleChecks {
  const ScheduleChecks({
    required this.scheduled,
    required this.pending,
    required this.outside,
    required this.confirmed,
    required this.fieldClashes,
    required this.teamClashes,
  });

  final int scheduled;
  final int pending;
  final int outside;
  final int confirmed;
  final List<String> fieldClashes;
  final List<String> teamClashes;

  bool get clean => fieldClashes.isEmpty && teamClashes.isEmpty;

  List<String> get problems => [...fieldClashes, ...teamClashes];

  factory ScheduleChecks.of(List<PlanningGame> games) {
    final fieldUse = <String, List<PlanningGame>>{};
    final teamUse = <String, List<PlanningGame>>{};
    final teamNames = <String, String>{};
    var scheduled = 0;
    var pending = 0;
    var outside = 0;
    var confirmed = 0;

    for (final game in games) {
      if (game.scheduled) {
        scheduled++;
      } else {
        pending++;
      }
      if (game.outsidePreferences) {
        outside++;
      }
      if (game.confirmed) {
        confirmed++;
      }

      final start = game.localStart;
      if (start == null) {
        continue;
      }

      final time = start.millisecondsSinceEpoch;
      final fieldKey = game.fieldId ?? game.field;
      if (fieldKey != null) {
        fieldUse.putIfAbsent('$fieldKey@$time', () => []).add(game);
      }

      final homeKey = '${game.homeId}@$time';
      final awayKey = '${game.awayId}@$time';
      teamUse.putIfAbsent(homeKey, () => []).add(game);
      teamUse.putIfAbsent(awayKey, () => []).add(game);
      teamNames[homeKey] = game.home;
      teamNames[awayKey] = game.away;
    }

    return ScheduleChecks(
      scheduled: scheduled,
      pending: pending,
      outside: outside,
      confirmed: confirmed,
      fieldClashes: [
        for (final use in fieldUse.values)
          if (use.length > 1)
            'El campo ${use.first.field ?? ''} tiene ${use.length} partidos el '
                '${planningDate(use.first.localStart!)} a las ${planningHour(use.first.localStart!)}.',
      ],
      teamClashes: [
        for (final entry in teamUse.entries)
          if (entry.value.length > 1)
            '${teamNames[entry.key]} juega ${entry.value.length} partidos el '
                '${planningDate(entry.value.first.localStart!)} a las ${planningHour(entry.value.first.localStart!)}.',
      ],
    );
  }
}
