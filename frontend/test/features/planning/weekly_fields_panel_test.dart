import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../lib/features/planning/data/field_week_cells_api.dart';
import '../../../lib/features/planning/data/planning_api.dart';
import '../../../lib/features/planning/domain/field_week_cells.dart';
import '../../../lib/features/planning/presentation/opening_grid.dart';
import '../../../lib/features/planning/presentation/weekly_fields_panel.dart';

class _FakeApi extends PlanningApi {
  _FakeApi() : super(Dio());

  @override
  Future<List<Map<String, dynamic>>> fields() async => [
        {
          'id': 'f1',
          'name': 'Campo A',
          'venueName': 'Polideportivo Norte',
          'days': ['MONDAY', 'TUESDAY'],
          'hours': ['18:00:00', '19:00:00'],
        },
        {
          'id': 'f2',
          'name': 'Campo B',
          'venueName': 'Polideportivo Sur',
          'days': ['SATURDAY'],
          'hours': ['10:00:00'],
        },
      ];

  @override
  Future<List<Map<String, dynamic>>> availability(String season, int week) async => [
        {'fieldId': 'f1', 'enabled': true},
        {'fieldId': 'f2', 'enabled': false},
      ];
}

Map<String, dynamic> _cellsJson(Set<String> open) => {
      'fieldId': 'f1',
      'fieldName': 'Campo A',
      'baseDays': ['MONDAY', 'TUESDAY'],
      'baseHours': ['18:00:00', '19:00:00'],
      'openCells': [
        for (final key in open) {'day': dayOfKey(key), 'hour': '${hourOfKey(key)}:00'},
      ],
      'overrides': <Map<String, dynamic>>[],
    };

class _FakeCellsApi extends FieldWeekCellsApi {
  _FakeCellsApi() : super(Dio());

  final saved = <Set<String>>[];

  @override
  Future<List<FieldWeekCells>> week(String seasonId, int week) async => [
        FieldWeekCells.fromJson(
          _cellsJson({'MONDAY|18:00', 'MONDAY|19:00', 'TUESDAY|18:00', 'TUESDAY|19:00'}),
        ),
      ];

  @override
  Future<FieldWeekCells> save(String seasonId, int week, String fieldId, Set<String> openCells) async {
    saved.add({...openCells});
    return FieldWeekCells.fromJson(_cellsJson(openCells));
  }
}

Widget _panel(_FakeCellsApi cellsApi, List<bool> dirtyStates) => ProviderScope(
      overrides: [
        planningApiProvider.overrideWithValue(_FakeApi()),
        fieldWeekCellsApiProvider.overrideWithValue(cellsApi),
      ],
      child: MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: WeeklyFieldsPanel(
              seasonId: 's1',
              week: 3,
              weekCount: 10,
              range: '10/03/2027 — 16/03/2027',
              canManage: true,
              locked: false,
              onDirty: dirtyStates.add,
              onBusy: (_) {},
              onSaved: () {},
              onBackToCalendar: () {},
            ),
          ),
        ),
      ),
    );

void _bigScreen(WidgetTester tester) {
  tester.view.physicalSize = const Size(1000, 3200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets('the grid marks open and closed hours with icons', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: OpeningGrid(
            days: {'MONDAY', 'TUESDAY'},
            hours: {'18:00', '19:00'},
            enabled: true,
          ),
        ),
      ),
    );

    expect(find.byIcon(Icons.check), findsNWidgets(4));
    expect(find.byIcon(Icons.remove), findsNWidgets(10));
    expect(find.text('Lun'), findsOneWidget);
    expect(find.text('18:00'), findsOneWidget);
  });

  testWidgets('enabling a field makes the week dirty and unlocks saving', (tester) async {
    _bigScreen(tester);
    final dirtyStates = <bool>[];

    await tester.pumpWidget(_panel(_FakeCellsApi(), dirtyStates));
    await tester.pumpAndSettle();

    FilledButton saveButton() => tester.widget<FilledButton>(
          find.byWidgetPredicate((w) => w is FilledButton),
        );

    expect(find.text('1 de 2'), findsOneWidget);
    expect(saveButton().onPressed, isNull);

    await tester.tap(find.text('Campo B'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();

    expect(find.text('2 de 2'), findsOneWidget);
    expect(dirtyStates.last, isTrue);
    expect(saveButton().onPressed, isNotNull);
  });

  testWidgets('the hours of a field change only after pressing edit and save', (tester) async {
    _bigScreen(tester);
    final cellsApi = _FakeCellsApi();
    final dirtyStates = <bool>[];

    await tester.pumpWidget(_panel(cellsApi, dirtyStates));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('cell-MONDAY|18:00')));
    await tester.pumpAndSettle();
    expect(find.text('Guardar horas de esta semana'), findsNothing);

    await tester.tap(find.text('Editar horas de esta semana'));
    await tester.pumpAndSettle();
    expect(find.text('Guardar horas de esta semana'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('cell-MONDAY|18:00')));
    await tester.pumpAndSettle();
    expect(dirtyStates.last, isTrue);

    await tester.tap(find.text('Guardar horas de esta semana'));
    await tester.pumpAndSettle();

    expect(cellsApi.saved.single, {'MONDAY|19:00', 'TUESDAY|18:00', 'TUESDAY|19:00'});
    expect(dirtyStates.last, isFalse);
    expect(find.text('Editar horas de esta semana'), findsOneWidget);
  });

  testWidgets('cancelling an edit with changes asks first and saves nothing', (tester) async {
    _bigScreen(tester);
    final cellsApi = _FakeCellsApi();

    await tester.pumpWidget(_panel(cellsApi, <bool>[]));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Editar horas de esta semana'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('cell-MONDAY|18:00')));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Cancelar edición'));
    await tester.pumpAndSettle();
    expect(find.text('¿Descartar los cambios de horas?'), findsOneWidget);

    await tester.tap(find.text('Continuar'));
    await tester.pumpAndSettle();

    expect(cellsApi.saved, isEmpty);
    expect(find.text('Editar horas de esta semana'), findsOneWidget);
  });
}
