import 'package:flutter_test/flutter_test.dart';
import 'package:orchedule_app/features/audit/domain/audit_report.dart';

import 'audit_test_data.dart';

void main() {
  group('AuditReport.fromJson', () {
    test('lee el contrato completo del backend', () {
      final report = AuditReport.fromJson(sampleJson());

      expect(report.seasonId, seasonA);
      expect(report.generatedAt, DateTime.utc(2035, 2, 1, 10));
      expect(report.compliant, isTrue);
      expect(report.evaluatedGames, 4);
      expect(report.pendingGames, 1);
      expect(report.league.rating, FairnessRating.excellent);
      expect(report.league.meanScore, 88.4);
      expect(report.rules, hasLength(3));
      expect(report.teams, hasLength(2));
    });

    test('un incumplimiento conserva el total real aunque el detalle esté recortado', () {
      final rule = AuditReport.fromJson(sampleJson()).rules[1];

      expect(rule.status, AuditRuleStatus.fail);
      expect(rule.violationCount, 60);
      expect(rule.violations, hasLength(1));
      expect(rule.hiddenViolations, 59);
      expect(rule.notes, hasLength(1));
    });

    test('los valores desconocidos y los campos opcionales ausentes no rompen el parseo', () {
      final rule = AuditReport.fromJson(sampleJson()).rules[2];

      expect(rule.status, AuditRuleStatus.notApplicable);
      expect(rule.violations, isEmpty);
      expect(rule.notes, isEmpty);
    });

    test('acepta enteros donde se esperan decimales y respeta los nulos', () {
      final team = AuditReport.fromJson(sampleJson()).teams.first;

      expect(team.hourEvenness, 1.0);
      expect(team.firstOptionShare, isNull);
      expect(AuditReport.fromJson(sampleJson()).teams.last.score, isNull);
    });

    test('un campo obligatorio ausente lanza FormatException', () {
      final json = sampleJson()..remove('compliant');

      expect(() => AuditReport.fromJson(json), throwsFormatException);
    });

    test('sin resumen de liga lanza FormatException', () {
      final json = sampleJson()..remove('league');

      expect(() => AuditReport.fromJson(json), throwsFormatException);
    });

    test('una fecha inválida lanza FormatException', () {
      final json = sampleJson()..['generatedAt'] = 'ayer';

      expect(() => AuditReport.fromJson(json), throwsFormatException);
    });
  });

  group('teamsWorstFirst', () {
    test('ordena de menor a mayor puntuación y deja los equipos sin puntuación al final', () {
      final report = AuditReport.fromJson(sampleJson());

      final names = report.teamsWorstFirst.map((t) => t.teamName).toList();

      expect(names, ['Equipo 1', 'Equipo sin partidos']);
    });

    test('no modifica la lista original', () {
      final report = sampleReport();

      expect(report.teamsWorstFirst.first.teamName, 'Equipo B');
      expect(report.teams.first.teamName, 'Equipo A');
    });
  });
}
