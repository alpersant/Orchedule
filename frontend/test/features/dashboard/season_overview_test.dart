import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../lib/core/theme/app_theme.dart';
import '../../../lib/features/dashboard/domain/season_overview.dart';
import '../../../lib/features/dashboard/presentation/season_overview_section.dart';
import '../../../lib/features/planning/domain/planning_view.dart';

PlanningGame _game(int n, {int round = 1, bool scheduled = true, bool outside = false}) => PlanningGame(
      id: 'g$n',
      homeId: 'h$n',
      awayId: 'a$n',
      home: 'Local $n',
      away: 'Visitante $n',
      round: round,
      field: scheduled ? 'Campo A' : null,
      fieldId: scheduled ? 'f1' : null,
      localStart: scheduled ? DateTime(2027, 3, 14, 9 + n) : null,
      outsidePreferences: outside,
    );

PlanningView _plan({required bool configured}) => PlanningView(
      seasonId: 's1',
      name: 'Primavera 2027',
      start: '2027-03-01',
      end: '2027-05-30',
      canManage: true,
      mode: configured ? 'SINGLE' : null,
      teams: const [],
      rounds: configured
          ? const [
              PlanningRound(id: 'r1', status: 'CONFIRMED', number: 1, week: 1, version: 1, assignedCount: 2),
              PlanningRound(
                id: 'r2',
                status: 'DRAFT',
                number: 2,
                week: 2,
                version: 1,
                assignedCount: 1,
                pendingCount: 1,
              ),
            ]
          : const [],
      games: configured
          ? [
              _game(1),
              _game(2, outside: true),
              _game(3, round: 2),
              _game(4, round: 2, scheduled: false),
            ]
          : const [],
      legacy: const [],
      legacyAssignments: const [],
      fairness: const [],
      audit: const [
        {
          'action': 'CONFIRM_1',
          'created_at': '2027-03-02T10:30:00',
          'actor_name': 'Marta',
        },
      ],
    );

const _fields = [
  {'id': 'f1', 'name': 'Campo A'},
  {'id': 'f2', 'name': 'Campo B'},
];

void main() {
  test('a partly scheduled season reports progress and what is left', () {
    final overview = SeasonOverview.from(_plan(configured: true), _fields);

    expect(overview.teams, 8);
    expect(overview.fields, 2);
    expect(overview.scheduled, 3);
    expect(overview.pending, 1);
    expect(overview.outside, 1);
    expect(overview.roundsConfirmed, 1);
    expect(overview.headline, '3 de 4 partidos tienen horario; quedan 1 por resolver.');
    expect(overview.actionLabel, 'Resolver pendientes');
    expect(overview.stepsDone, 3);
    expect(overview.steps[3].state, SetupState.inProgress);
    expect(overview.steps[4].detail, '1 de 2 jornadas publicadas');
  });

  test('a season without calendar asks to create it', () {
    final overview = SeasonOverview.from(_plan(configured: false), const []);

    expect(overview.headline, startsWith('Crea el calendario'));
    expect(overview.actionLabel, 'Crear calendario');
    expect(overview.stepsDone, 0);
    expect(overview.steps.first.state, SetupState.todo);
  });

  testWidgets('the overview shows the figures, the steps and the activity', (tester) async {
    tester.view.physicalSize = const Size(1200, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    var opened = false;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: SingleChildScrollView(
            child: SeasonOverviewView(
              data: SeasonOverview.from(_plan(configured: true), _fields),
              period: '01/03/2027 — 30/05/2027 · 13 semanas',
              onOpenSchedule: () => opened = true,
              onRefresh: () {},
            ),
          ),
        ),
      ),
    );

    expect(find.text('Primavera 2027'), findsOneWidget);
    expect(find.text('3 de 4 partidos tienen horario; quedan 1 por resolver.'), findsOneWidget);
    expect(find.text('3 de 4'), findsOneWidget);
    expect(find.text('3 de 5 pasos completados'), findsOneWidget);
    expect(find.text('En curso'), findsNWidgets(2));
    expect(find.text('Se confirmó la jornada 1'), findsOneWidget);

    await tester.tap(find.text('Resolver pendientes'));
    expect(opened, isTrue);
  });
}
