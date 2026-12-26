import 'package:flutter/material.dart';

import '../domain/audit_report.dart';
import 'audit_labels.dart';
import 'heat_table.dart';

/// Quién juega cuándo: partidos de cada equipo por día y por hora, con los datos del informe del servidor.
class AuditHeatSection extends StatelessWidget {
  const AuditHeatSection({required this.report, super.key});

  final AuditReport report;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final teams = [...report.teams]..sort((a, b) => a.teamName.compareTo(b.teamName));

    final dayKeys = orderedDays({
      for (final team in teams)
        for (final key in team.gamesByDay.keys) key: 0,
    }).map((entry) => entry.key).toList(growable: false);

    final hourKeys = orderedHours({
      for (final team in teams)
        for (final key in team.gamesByHour.keys) key: 0,
    }).map((entry) => entry.key).toList(growable: false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Quién juega cuándo', style: textTheme.titleLarge),
        const SizedBox(height: 4),
        Text(
          'Partidos de cada equipo por día y por hora. Un reparto equilibrado tiene tonos '
          'parecidos a lo largo de cada fila.',
          style: textTheme.bodySmall,
        ),
        const SizedBox(height: 8),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: dayKeys.isEmpty
                ? const Text('Cuando haya partidos con horario verás aquí cómo se reparten.')
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Por día', style: textTheme.titleSmall),
                      const SizedBox(height: 8),
                      HeatTable(
                        rowLabels: [for (final team in teams) team.teamName],
                        columnLabels: [for (final key in dayKeys) _short(dayLabel(key))],
                        values: [
                          for (final team in teams) [for (final key in dayKeys) team.gamesByDay[key] ?? 0],
                        ],
                      ),
                      const SizedBox(height: 20),
                      Text('Por hora', style: textTheme.titleSmall),
                      const SizedBox(height: 8),
                      HeatTable(
                        rowLabels: [for (final team in teams) team.teamName],
                        columnLabels: hourKeys,
                        values: [
                          for (final team in teams) [for (final key in hourKeys) team.gamesByHour[key] ?? 0],
                        ],
                      ),
                    ],
                  ),
          ),
        ),
      ],
    );
  }

  static String _short(String label) => label.length <= 3 ? label : label.substring(0, 3);
}
