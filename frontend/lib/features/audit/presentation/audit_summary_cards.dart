import 'package:flutter/material.dart';

import '../domain/audit_report.dart';
import 'audit_labels.dart';

/// Resumen del informe en tres tarjetas. El estado nunca depende solo del color:
/// cada tarjeta lleva icono y texto.
class AuditSummaryCards extends StatelessWidget {
  const AuditSummaryCards({required this.report, super.key});

  final AuditReport report;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final failing = report.failingRules;
    final applicable = report.rules.where((r) => r.status != AuditRuleStatus.notApplicable).length;
    final league = report.league;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 16,
          runSpacing: 16,
          children: [
            _SummaryCard(
              icon: report.compliant ? Icons.verified_outlined : Icons.error_outline,
              color: report.compliant ? statusColor(AuditRuleStatus.pass, scheme) : scheme.error,
              title: 'Reglas de competición',
              value: report.compliant
                  ? 'Se cumplen'
                  : '$failing ${failing == 1 ? 'regla incumplida' : 'reglas incumplidas'}',
              subtitle: '$applicable de ${report.rules.length} reglas con datos para comprobar',
            ),
            _SummaryCard(
              icon: ratingIcon(league.rating),
              color: ratingColor(league.rating, scheme),
              title: 'Equidad entre equipos',
              value: ratingLabel(league.rating),
              subtitle: league.meanScore == null
                  ? 'Todavía no hay partidos evaluados'
                  : 'Media ${formatScore(league.meanScore)} · peor equipo ${formatScore(league.minScore)}'
                      ' · brecha ${formatScore(league.gap)}',
            ),
            _SummaryCard(
              icon: Icons.sports_soccer_outlined,
              color: scheme.primary,
              title: 'Partidos',
              value: '${report.evaluatedGames} evaluados',
              subtitle: '${report.pendingGames} pendientes de horario · '
                  '${report.includesDraft ? 'incluye borradores' : 'solo jornadas confirmadas'}',
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          'Informe generado el ${formatDateTime(report.generatedAt)} (zona ${report.zoneId})',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.icon,
    required this.color,
    required this.title,
    required this.value,
    required this.subtitle,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String value;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 260, maxWidth: 340),
      child: Semantics(
        container: true,
        label: '$title: $value. $subtitle',
        child: ExcludeSemantics(
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(icon, color: color, size: 32),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, style: textTheme.bodySmall),
                        const SizedBox(height: 4),
                        Text(
                          value,
                          style: textTheme.titleLarge?.copyWith(color: color, fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 4),
                        Text(subtitle, style: textTheme.bodySmall),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
