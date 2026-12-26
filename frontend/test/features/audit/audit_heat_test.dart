import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../lib/core/theme/app_theme.dart';
import '../../../lib/features/audit/domain/audit_report.dart';
import '../../../lib/features/audit/presentation/audit_heat_section.dart';
import '../../../lib/features/audit/presentation/heat_table.dart';

TeamFairness _team(String id, String name, Map<String, int> days, Map<String, int> hours) => TeamFairness(
      teamId: id,
      teamName: name,
      games: days.values.fold(0, (a, b) => a + b),
      gamesByDay: days,
      gamesByHour: hours,
      maxDayStreak: 1,
      maxHourStreak: 1,
      streakViolations: 0,
      dayEvenness: 1,
      hourEvenness: 1,
    );

AuditReport _report(List<TeamFairness> teams) => AuditReport(
      seasonId: 's1',
      generatedAt: DateTime(2027, 3, 1),
      zoneId: 'Europe/Madrid',
      includesDraft: false,
      evaluatedGames: 4,
      pendingGames: 0,
      compliant: true,
      rules: const [],
      league: const LeagueFairness(teamsEvaluated: 2, rating: FairnessRating.good),
      teams: teams,
    );

Future<void> _pump(WidgetTester tester, Widget child, {ThemeData? theme}) async {
  tester.view.physicalSize = const Size(1200, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    MaterialApp(
      theme: theme ?? AppTheme.light(),
      home: Scaffold(body: SingleChildScrollView(child: child)),
    ),
  );
}

void main() {
  testWidgets('the heat table writes the count in every cell', (tester) async {
    await _pump(
      tester,
      const HeatTable(
        rowLabels: ['Equipo A', 'Equipo B'],
        columnLabels: ['Lun', 'Mar'],
        values: [
          [2, 0],
          [1, 3],
        ],
      ),
    );

    expect(find.text('3'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.text('0'), findsOneWidget);
    expect(find.text('Equipo B'), findsOneWidget);
  });

  test('the text colour always reads on every shade, in light and dark themes', () {
    for (final theme in [AppTheme.light(), AppTheme.dark()]) {
      for (var step = 1; step <= 5; step++) {
        final fill = HeatTable.shade(theme.colorScheme, step);
        final text = HeatTable.textOn(fill);
        final a = fill.computeLuminance();
        final b = text.computeLuminance();
        final ratio = (a > b ? a + 0.05 : b + 0.05) / (a > b ? b + 0.05 : a + 0.05);

        expect(ratio, greaterThanOrEqualTo(4.5), reason: 'step $step');
      }
    }
  });

  testWidgets('the section shows who plays on which day and hour', (tester) async {
    await _pump(
      tester,
      AuditHeatSection(
        report: _report([
          _team('b', 'Equipo B', {'TUESDAY': 2}, {'19:00': 2}),
          _team('a', 'Equipo A', {'MONDAY': 1, 'TUESDAY': 1}, {'18:00': 1, '19:00': 1}),
        ]),
      ),
    );

    expect(find.text('Quién juega cuándo'), findsOneWidget);
    expect(find.text('Lun'), findsOneWidget);
    expect(find.text('Mar'), findsOneWidget);
    expect(find.text('18:00'), findsOneWidget);
    expect(find.text('Equipo A'), findsNWidgets(2));
  });

  testWidgets('without games the section says so instead of drawing empty tables', (tester) async {
    await _pump(tester, AuditHeatSection(report: _report([_team('a', 'Equipo A', {}, {})])));

    expect(find.text('Cuando haya partidos con horario verás aquí cómo se reparten.'), findsOneWidget);
    expect(find.byType(HeatTable), findsNothing);
  });
}
