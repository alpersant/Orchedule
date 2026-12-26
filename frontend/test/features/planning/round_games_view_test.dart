import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../lib/core/theme/app_theme.dart';
import '../../../lib/features/planning/domain/planning_view.dart';
import '../../../lib/features/planning/domain/schedule_checks.dart';
import '../../../lib/features/planning/presentation/round_games_view.dart';

PlanningGame _game(
  String id,
  String home,
  String away, {
  String? field,
  DateTime? start,
  String? homeFit,
  String? awayFit,
}) =>
    PlanningGame(
      id: id,
      homeId: 'h-$id',
      awayId: 'a-$id',
      home: home,
      away: away,
      round: 1,
      field: field,
      fieldId: field == null ? null : 'f-$field',
      localStart: start,
      homeFit: homeFit,
      awayFit: awayFit,
    );

Future<void> _pump(WidgetTester tester, List<PlanningGame> games) async {
  tester.view.physicalSize = const Size(1200, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      home: Scaffold(
        body: SingleChildScrollView(
          child: RoundGamesView(
            games: games,
            emptyMessage: 'No hay partidos.',
            cardBuilder: (context, game, dismiss) => Column(
              children: [
                Text('Detalle de ${game.home}'),
                TextButton(onPressed: dismiss, child: const Text('Cerrar')),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  final ten = DateTime(2027, 3, 14, 10);

  test('detects a field used twice at the same time', () {
    final checks = ScheduleChecks.of([
      _game('1', 'Rojos', 'Azules', field: 'Campo A', start: ten),
      _game('2', 'Verdes', 'Negros', field: 'Campo A', start: ten),
    ]);

    expect(checks.clean, isFalse);
    expect(checks.fieldClashes, hasLength(1));
  });

  test('a clean round counts scheduled and pending games', () {
    final checks = ScheduleChecks.of([
      _game('1', 'Rojos', 'Azules', field: 'Campo A', start: ten),
      _game('2', 'Blancos', 'Grises'),
    ]);

    expect(checks.clean, isTrue);
    expect(checks.scheduled, 1);
    expect(checks.pending, 1);
  });

  testWidgets('grid shows fields, badges and the pending section', (tester) async {
    await _pump(tester, [
      _game('1', 'Rojos', 'Azules', field: 'Campo A', start: ten, homeFit: 'FIRST', awayFit: 'SECOND'),
      _game('2', 'Verdes', 'Negros', field: 'Campo B', start: ten),
      _game('3', 'Blancos', 'Grises'),
    ]);

    expect(find.text('Sin solapamientos'), findsOneWidget);
    expect(find.text('Campo A'), findsOneWidget);
    expect(find.text('Campo B'), findsOneWidget);
    expect(find.text('Primera'), findsOneWidget);
    expect(find.text('Segunda'), findsOneWidget);
    expect(find.text('Sin horario o campo (1)'), findsOneWidget);
  });

  testWidgets('tapping a game opens its detail and it can be dismissed', (tester) async {
    await _pump(tester, [
      _game('1', 'Rojos', 'Azules', field: 'Campo A', start: ten),
    ]);

    await tester.tap(find.text('Rojos'));
    await tester.pumpAndSettle();
    expect(find.text('Detalle de Rojos'), findsOneWidget);

    await tester.tap(find.text('Cerrar'));
    await tester.pumpAndSettle();
    expect(find.text('Detalle de Rojos'), findsNothing);
  });

  testWidgets('the table view lists every game', (tester) async {
    await _pump(tester, [
      _game('1', 'Rojos', 'Azules', field: 'Campo A', start: ten),
      _game('3', 'Blancos', 'Grises'),
    ]);

    await tester.tap(find.text('Tabla'));
    await tester.pumpAndSettle();

    expect(find.byType(DataTable), findsOneWidget);
    expect(find.text('Rojos — Azules'), findsOneWidget);
    expect(find.text('Blancos — Grises'), findsOneWidget);
  });

  testWidgets('clashes are reported in the banner', (tester) async {
    await _pump(tester, [
      _game('1', 'Rojos', 'Azules', field: 'Campo A', start: ten),
      _game('2', 'Verdes', 'Negros', field: 'Campo A', start: ten),
    ]);

    expect(find.text('Hay solapamientos'), findsOneWidget);
  });
}
