import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../lib/features/planning/data/planning_api.dart';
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
    final dirtyStates = <bool>[];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [planningApiProvider.overrideWithValue(_FakeApi())],
        child: MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: WeeklyFieldsPanel(
                seasonId: 's1',
                week: 3,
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
      ),
    );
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
}
