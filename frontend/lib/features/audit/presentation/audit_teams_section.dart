import 'package:flutter/material.dart';

import '../domain/audit_report.dart';
import 'audit_labels.dart';

/// Equidad por equipo, del peor tratado al mejor, con el detalle del reparto al desplegar.
class AuditTeamsSection extends StatelessWidget {
  const AuditTeamsSection({required this.report, super.key});

  final AuditReport report;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final teams = report.teamsWorstFirst;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Equidad por equipo', style: textTheme.titleLarge),
        const SizedBox(height: 4),
        Text(
          'Puntuación de 0 a 100 que combina el reparto de días y horas, las rachas repetidas y el uso '
          'de las primeras opciones de cada equipo. Los equipos peor tratados aparecen primero.',
          style: textTheme.bodySmall,
        ),
        const SizedBox(height: 8),
        if (teams.isEmpty)
          const Card(child: Padding(padding: EdgeInsets.all(16), child: Text('La temporada no tiene equipos inscritos.')))
        else
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (final team in teams) _TeamTile(team: team),
              ],
            ),
          ),
      ],
    );
  }
}

class _TeamTile extends StatelessWidget {
  const _TeamTile({required this.team});

  final TeamFairness team;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final score = team.score;
    final color = scoreColor(score, scheme);
    final gamesLabel = '${team.games} ${team.games == 1 ? 'partido' : 'partidos'}';

    return ExpansionTile(
      key: PageStorageKey<String>('team-${team.teamId}'),
      title: Text(team.teamName),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (score != null)
              ExcludeSemantics(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: (score / 100).clamp(0.0, 1.0),
                    minHeight: 8,
                    color: color,
                    backgroundColor: scheme.surfaceContainerHighest,
                  ),
                ),
              ),
            const SizedBox(height: 4),
            Text(
              score == null
                  ? 'Sin partidos evaluados todavía'
                  : 'Puntuación ${formatScore(score)} de 100 · $gamesLabel',
              style: textTheme.bodySmall,
            ),
          ],
        ),
      ),
      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      expandedCrossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (team.games == 0)
          const Text('Cuando el equipo tenga partidos con horario verás aquí cómo se reparten.')
        else ...[
          _DistributionBars(
            title: 'Partidos por día',
            entries: [
              for (final entry in orderedDays(team.gamesByDay)) MapEntry(dayLabel(entry.key), entry.value),
            ],
          ),
          const SizedBox(height: 12),
          _DistributionBars(
            title: 'Partidos por hora',
            entries: orderedHours(team.gamesByHour),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _MetricChip('Reparto por día ${formatPercent(team.dayEvenness)}'),
              _MetricChip('Reparto por hora ${formatPercent(team.hourEvenness)}'),
              _MetricChip('Primeras opciones ${formatPercent(team.firstOptionShare)}'),
              _MetricChip('Racha máxima mismo día: ${team.maxDayStreak}'),
              _MetricChip('Racha máxima misma hora: ${team.maxHourStreak}'),
              _MetricChip('Ventanas repetidas: ${team.streakViolations}'),
            ],
          ),
        ],
      ],
    );
  }
}

class _MetricChip extends StatelessWidget {
  const _MetricChip(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Chip(label: Text(label), visualDensity: VisualDensity.compact);
  }
}

class _DistributionBars extends StatelessWidget {
  const _DistributionBars({required this.title, required this.entries});

  final String title;
  final List<MapEntry<String, int>> entries;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final maxCount = entries.fold<int>(0, (max, entry) => entry.value > max ? entry.value : max);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: textTheme.titleSmall),
        const SizedBox(height: 4),
        for (final entry in entries)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Semantics(
              label: '${entry.key}: ${entry.value} ${entry.value == 1 ? 'partido' : 'partidos'}',
              child: ExcludeSemantics(
                child: Row(
                  children: [
                    SizedBox(width: 96, child: Text(entry.key, style: textTheme.bodySmall)),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: maxCount == 0 ? 0 : entry.value / maxCount,
                          minHeight: 10,
                          color: scheme.primary,
                          backgroundColor: scheme.surfaceContainerHighest,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 32,
                      child: Text('${entry.value}', textAlign: TextAlign.end, style: textTheme.bodySmall),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}
