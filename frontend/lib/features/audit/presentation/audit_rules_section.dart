import 'package:flutter/material.dart';

import '../domain/audit_report.dart';
import 'audit_labels.dart';

/// Lista de reglas con su estado. Las que incumplen se muestran desplegadas.
class AuditRulesSection extends StatelessWidget {
  const AuditRulesSection({required this.rules, super.key});

  final List<AuditRuleResult> rules;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Reglas de competición', style: textTheme.titleLarge),
        const SizedBox(height: 8),
        Card(
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (final rule in rules) _RuleTile(rule: rule),
            ],
          ),
        ),
      ],
    );
  }
}

class _RuleTile extends StatelessWidget {
  const _RuleTile({required this.rule});

  final AuditRuleResult rule;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = statusColor(rule.status, scheme);

    return ExpansionTile(
      key: PageStorageKey<String>('rule-${rule.code}'),
      initiallyExpanded: rule.status == AuditRuleStatus.fail,
      leading: Icon(statusIcon(rule.status), color: color, semanticLabel: ruleStatusLabel(rule.status)),
      title: Text(ruleTitle(rule.code)),
      subtitle: Text(ruleSummary(rule)),
      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      expandedCrossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(ruleDescription(rule.code), style: Theme.of(context).textTheme.bodyMedium),
        for (final note in rule.notes)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.info_outline, size: 18),
                const SizedBox(width: 8),
                Expanded(child: Text(note)),
              ],
            ),
          ),
        if (rule.violations.isNotEmpty) const SizedBox(height: 12),
        for (final violation in rule.violations)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.chevron_right, color: color),
            title: Text(violation.message),
            subtitle: violation.roundNumber == null ? null : Text('Jornada ${violation.roundNumber}'),
          ),
        if (rule.hiddenViolations > 0)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              '… y ${rule.hiddenViolations} ${rule.hiddenViolations == 1 ? 'incumplimiento más' : 'incumplimientos más'}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
      ],
    );
  }
}
