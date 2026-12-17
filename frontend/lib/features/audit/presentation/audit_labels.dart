import 'package:flutter/material.dart';

import '../../planning/presentation/spanish_weekdays.dart';
import '../domain/audit_report.dart';

/// Umbrales de valoración por equipo. Mantener en sintonía con
/// `FairnessCalculator` del backend (EXCELLENT ≥ 85, GOOD ≥ 70, ACCEPTABLE ≥ 50).
const double kExcellentFrom = 85;
const double kGoodFrom = 70;
const double kAcceptableFrom = 50;

// Colores de estado con contraste mínimo de 4,5:1 sobre las tarjetas en tema claro y oscuro.
// La pareja (claro, oscuro) se elige según el brillo del tema.
const (Color, Color) _excellent = (Color(0xFF1B6E34), Color(0xFF7ED68A));
const (Color, Color) _good = (Color(0xFF3F6B12), Color(0xFFB5D96B));
const (Color, Color) _acceptable = (Color(0xFF8A5A00), Color(0xFFFFC857));

Color _pick((Color, Color) pair, ColorScheme scheme) =>
    scheme.brightness == Brightness.dark ? pair.$2 : pair.$1;

const List<String> _weekdayOrder = [
  'MONDAY',
  'TUESDAY',
  'WEDNESDAY',
  'THURSDAY',
  'FRIDAY',
  'SATURDAY',
  'SUNDAY',
];

String ruleTitle(String code) => switch (code) {
      'REST_PERIOD' => 'Descanso mínimo entre partidos',
      'MAX_MATCHES_PER_WEEK' => 'Máximo de partidos por semana',
      'REPETITION_LIMIT' => 'Rotación de día y hora',
      'PREFERENCE_COMPLIANCE' => 'Preferencias de los equipos',
      'FIELD_OVERLAP' => 'Un partido por campo y hora',
      _ => code,
    };

String ruleDescription(String code) => switch (code) {
      'REST_PERIOD' => 'Cada equipo descansa el tiempo mínimo configurado entre el final de un partido y el siguiente.',
      'MAX_MATCHES_PER_WEEK' => 'Ningún equipo juega más partidos por semana natural que el máximo configurado.',
      'REPETITION_LIMIT' => 'Nadie juega tres jornadas seguidas el mismo día de la semana ni a la misma hora.',
      'PREFERENCE_COMPLIANCE' => 'Las preferencias de días y horas son orientativas: el calendario siempre se genera y '
          'aquí se listan los partidos que quedan fuera de ellas.',
      'FIELD_OVERLAP' => 'Ningún campo alberga dos partidos a la vez.',
      _ => 'Regla de competición.',
    };

String ruleStatusLabel(AuditRuleStatus status) => switch (status) {
      AuditRuleStatus.pass => 'Cumple',
      AuditRuleStatus.fail => 'Incumple',
      AuditRuleStatus.notApplicable => 'Sin datos suficientes',
    };

String ruleSummary(AuditRuleResult rule) => switch (rule.status) {
      AuditRuleStatus.pass when rule.code == 'PREFERENCE_COMPLIANCE' && rule.violationCount > 0 =>
        'Informativo · ${rule.violationCount} ${rule.violationCount == 1 ? 'caso' : 'casos'} '
            'fuera de preferencias de ${rule.checked} comprobaciones',
      AuditRuleStatus.pass => 'Cumple · ${rule.checked} comprobaciones',
      AuditRuleStatus.fail =>
        'Incumple · ${rule.violationCount} ${rule.violationCount == 1 ? 'incumplimiento' : 'incumplimientos'}'
            ' de ${rule.checked} comprobaciones',
      AuditRuleStatus.notApplicable => 'Sin datos suficientes para comprobarla todavía',
    };

IconData statusIcon(AuditRuleStatus status) => switch (status) {
      AuditRuleStatus.pass => Icons.check_circle,
      AuditRuleStatus.fail => Icons.cancel,
      AuditRuleStatus.notApplicable => Icons.remove_circle_outline,
    };

Color statusColor(AuditRuleStatus status, ColorScheme scheme) => switch (status) {
      AuditRuleStatus.pass => _pick(_excellent, scheme),
      AuditRuleStatus.fail => scheme.error,
      AuditRuleStatus.notApplicable => scheme.onSurfaceVariant,
    };

String ratingLabel(FairnessRating rating) => switch (rating) {
      FairnessRating.excellent => 'Excelente',
      FairnessRating.good => 'Buena',
      FairnessRating.acceptable => 'Aceptable',
      FairnessRating.needsAttention => 'Requiere atención',
      FairnessRating.notAvailable => 'Sin datos',
    };

IconData ratingIcon(FairnessRating rating) => switch (rating) {
      FairnessRating.excellent || FairnessRating.good => Icons.balance,
      FairnessRating.acceptable => Icons.warning_amber_rounded,
      FairnessRating.needsAttention => Icons.report_problem_outlined,
      FairnessRating.notAvailable => Icons.hourglass_empty,
    };

Color ratingColor(FairnessRating rating, ColorScheme scheme) => switch (rating) {
      FairnessRating.excellent => _pick(_excellent, scheme),
      FairnessRating.good => _pick(_good, scheme),
      FairnessRating.acceptable => _pick(_acceptable, scheme),
      FairnessRating.needsAttention => scheme.error,
      FairnessRating.notAvailable => scheme.onSurfaceVariant,
    };

Color scoreColor(double? score, ColorScheme scheme) {
  if (score == null) return scheme.onSurfaceVariant;
  if (score >= kExcellentFrom) return _pick(_excellent, scheme);
  if (score >= kGoodFrom) return _pick(_good, scheme);
  if (score >= kAcceptableFrom) return _pick(_acceptable, scheme);
  return scheme.error;
}

/// `82.5` → `82,5`; nulo → raya.
String formatScore(double? value) => value == null ? '—' : value.toStringAsFixed(1).replaceAll('.', ',');

String formatPercent(double? value) => value == null ? '—' : '${(value * 100).round()} %';

String formatDateTime(DateTime value) {
  final local = value.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(local.day)}/${two(local.month)}/${local.year} ${two(local.hour)}:${two(local.minute)}';
}

String dayLabel(String serverDay) => weekdayEs(serverDay);

/// Días en orden de calendario; cualquier clave desconocida va al final.
List<MapEntry<String, int>> orderedDays(Map<String, int> byDay) {
  final entries = byDay.entries.toList();
  int rank(String key) {
    final index = _weekdayOrder.indexOf(key);
    return index < 0 ? _weekdayOrder.length : index;
  }

  entries.sort((a, b) {
    final byRank = rank(a.key).compareTo(rank(b.key));
    return byRank != 0 ? byRank : a.key.compareTo(b.key);
  });
  return entries;
}

List<MapEntry<String, int>> orderedHours(Map<String, int> byHour) {
  final entries = byHour.entries.toList();
  entries.sort((a, b) => a.key.compareTo(b.key));
  return entries;
}
