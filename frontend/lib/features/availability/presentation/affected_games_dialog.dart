import 'package:flutter/material.dart';

import '../domain/affected_game.dart';
import 'block_format.dart';

/// "Norte – Sur".
String affectedGameLine(AffectedGame game) => '${game.home} – ${game.away}';

/// Date, place, round and season of a game, in the time zone of the device.
String affectedGameDetail(AffectedGame game) {
  final local = game.at.toLocal();
  final parts = <String>['${blockDate(local)} ${blockTime(local)}'];

  final place = [game.venue, game.field].whereType<String>().where((text) => text.isNotEmpty).join(' · ');
  if (place.isNotEmpty) {
    parts.add(place);
  }

  final round = game.roundNumber;
  parts.add(round == null ? game.statusLabel : 'Jornada $round (${game.statusLabel.toLowerCase()})');

  final season = game.seasonName;
  if (season != null && season.isNotEmpty) {
    parts.add(season);
  }

  return parts.join(' · ');
}

/// Lists the games that fall inside the block. Returns true when the user wants to save it anyway.
Future<bool> confirmAffectedGames(BuildContext context, List<AffectedGame> games) async {
  const shown = 10;

  final result = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(games.length == 1 ? 'Hay 1 partido afectado' : 'Hay ${games.length} partidos afectados'),
      scrollable: true,
      content: SizedBox(
        width: 520,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Estos partidos ya tienen horario dentro del periodo bloqueado. '
              'Seguirán asignados hasta que regeneres la jornada o los muevas a mano.',
            ),
            const SizedBox(height: 12),
            for (final game in games.take(shown))
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(affectedGameLine(game), style: const TextStyle(fontWeight: FontWeight.w600)),
                    Text(affectedGameDetail(game)),
                  ],
                ),
              ),
            if (games.length > shown) Text('y ${games.length - shown} más'),
          ],
        ),
      ),
      actions: [
        OutlinedButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text('Volver'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: const Text('Guardar de todos modos'),
        ),
      ],
    ),
  );

  return result == true;
}

/// The check could not be done. Returns true when the user wants to save the block without it.
Future<bool> confirmImpactCheckFailed(BuildContext context) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('No se pudo comprobar'),
      content: const Text(
        'No se han podido consultar los partidos que caen en este periodo. '
        '¿Quieres guardar el bloqueo igualmente?',
      ),
      actions: [
        OutlinedButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text('Volver'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: const Text('Guardar igualmente'),
        ),
      ],
    ),
  );

  return result == true;
}
