import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../lib/core/layout/selected_season.dart';
import '../../../lib/core/theme/app_theme.dart';
import '../../../lib/features/planning/domain/planning_view.dart';
import '../../../lib/features/seasons/domain/season.dart';
import '../../../lib/features/seasons/domain/season_format.dart';
import '../../../lib/features/seasons/domain/season_rounds.dart';
import '../../../lib/features/seasons/presentation/season_detail_page.dart';

PlanningGame _game(
  String id,
  String home,
  String away,
  int round, {
  DateTime? start,
  String? homeFit,
  String? awayFit,
  bool confirmed = false,
  bool outside = false,
}) =>
    PlanningGame(
      id: id,
      homeId: home,
      awayId: away,
      home: 'Equipo $home',
      away: 'Equipo $away',
      round: round,
      field: start == null ? null : 'Campo 1',
      fieldId: start == null ? null : 'f1',
      localStart: start,
      homeFit: homeFit,
      awayFit: awayFit,
      confirmed: confirmed,
      outsidePreferences: outside,
    );

PlanningView _plan() => PlanningView(
      seasonId: 's1',
      name: 'Primavera 2027',
      start: '2027-03-01',
      end: '2027-04-11',
      canManage: true,
      mode: 'SINGLE',
      teams: const [],
      rounds: const [
        PlanningRound(id: 'r1', status: 'CONFIRMED', number: 1, week: 1, version: 1, assignedCount: 2),
        PlanningRound(id: 'r2', status: 'DRAFT', number: 2, week: 2, version: 1, pendingCount: 2),
      ],
      games: [
        _game('g1', 'A', 'B', 1,
            start: DateTime(2027, 3, 2, 18), homeFit: 'FIRST', awayFit: 'SECOND', confirmed: true),
        _game('g2', 'C', 'D', 1,
            start: DateTime(2027, 3, 2, 19), homeFit: 'OUTSIDE', awayFit: 'OUTSIDE', outside: true),
        _game('g3', 'A', 'C', 2),
        _game('g4', 'B', 'D', 2),
      ],
      legacy: const [],
      legacyAssignments: const [],
      fairness: const [],
      audit: const [],
    );

Future<void> _pump(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1200, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        seasonPlanProvider('s1').overrideWith((ref) async => _plan()),
        seasonChoicesProvider.overrideWith(
          (ref) async => [
            Season(
              id: 's1',
              competitionId: 'c1',
              name: 'Primavera 2027',
              startDate: DateTime(2027, 3, 1),
              endDate: DateTime(2027, 4, 11),
              status: SeasonStatus.active,
              active: true,
            ),
          ],
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.light(),
        home: SeasonDetailPage(seasonId: 's1', clock: () => DateTime(2027, 3, 2)),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  test('the season range is short and writes the year once when it can', () {
    expect(seasonRange(DateTime(2026, 10, 26), DateTime(2026, 11, 22)), '26 oct – 22 nov 2026');
    expect(seasonRange(DateTime(2027, 8, 1), DateTime(2028, 5, 31)), '1 ago 2027 – 31 may 2028');
    expect(seasonWeeks(DateTime(2026, 10, 26), DateTime(2026, 11, 22)), 4);
  });

  test('the current round is the first one that has not ended', () {
    final plan = _plan();

    expect(pickCurrentRound(plan, DateTime(2027, 2, 1))?.number, 1);
    expect(pickCurrentRound(plan, DateTime(2027, 3, 10))?.number, 2);
    expect(pickCurrentRound(plan, DateTime(2027, 6, 1))?.number, 2);
  });

  test('games without a schedule go last in their own group', () {
    final groups = groupGamesByDay(_plan().games);

    expect(groups.length, 2);
    expect(groups.first.day, DateTime(2027, 3, 2));
    expect(groups.first.games.length, 2);
    expect(groups.last.day, isNull);
  });

  test('each team shows how many of its games are on its first option', () {
    final lines = {for (final line in teamLines(_plan())) line.name: line};

    expect(lines['Equipo A']?.firstPercent, 100);
    expect(lines['Equipo B']?.firstPercent, 0);
    expect(lines['Equipo C']?.games, 1);
  });

  testWidgets('opening a season shows where it stands before anything to edit', (tester) async {
    await _pump(tester);

    expect(find.text('Primavera 2027'), findsOneWidget);
    expect(find.text('Activa'), findsOneWidget);
    expect(find.text('Abrir calendario'), findsOneWidget);
    expect(find.text('Resumen'), findsOneWidget);
    expect(find.text('Jornada 1'), findsOneWidget);
    expect(find.text('1 de 2'), findsOneWidget);
  });

  testWidgets('the games tab lists the round by day and can be searched', (tester) async {
    await _pump(tester);

    await tester.tap(find.text('Partidos'));
    await tester.pumpAndSettle();

    expect(find.text('Equipo A vs Equipo B'), findsOneWidget);
    expect(find.text('Publicado'), findsOneWidget);
    expect(find.text('Fuera de preferencias'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Equipo C');
    await tester.pumpAndSettle();

    expect(find.text('Equipo A vs Equipo B'), findsNothing);
    expect(find.text('Equipo C vs Equipo D'), findsOneWidget);
  });

  testWidgets('the teams tab shows each team with a link to its preferences', (tester) async {
    await _pump(tester);

    await tester.tap(find.text('Equipos'));
    await tester.pumpAndSettle();

    expect(find.text('Equipo A'), findsOneWidget);
    expect(find.text('1 partido · 100 % en su primera opción'), findsOneWidget);
    expect(find.byTooltip('Preferencias de Equipo A'), findsOneWidget);
  });
}
