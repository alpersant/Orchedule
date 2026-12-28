import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../lib/features/planning/domain/field_week_cells.dart';
import '../../../lib/features/planning/presentation/week_cells_grid.dart';

FieldWeekCells sample() => FieldWeekCells.fromJson({
      'fieldId': 'f1',
      'fieldName': 'Campo A',
      'baseDays': ['MONDAY', 'TUESDAY'],
      'baseHours': ['18:00:00', '19:00:00'],
      'openCells': [
        {'day': 'MONDAY', 'hour': '18:00:00'},
        {'day': 'MONDAY', 'hour': '19:00:00'},
        {'day': 'TUESDAY', 'hour': '18:00:00'},
        {'day': 'SATURDAY', 'hour': '10:00:00'},
      ],
      'overrides': [
        {'day': 'TUESDAY', 'hour': '19:00:00', 'open': false},
        {'day': 'SATURDAY', 'hour': '10:00:00', 'open': true},
      ],
    });

void main() {
  testWidgets('every state has its own icon', (tester) async {
    final cells = sample();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: WeekCellsGrid(cells: cells, open: cells.openCells, fieldEnabled: true),
          ),
        ),
      ),
    );

    expect(find.byIcon(Icons.check), findsNWidgets(3));
    expect(find.byIcon(Icons.add), findsOneWidget);
    expect(find.byIcon(Icons.close), findsOneWidget);
    expect(find.byIcon(Icons.remove), findsNWidgets(65));
  });

  testWidgets('the grid does not react to taps while it is not editing', (tester) async {
    final cells = sample();
    final tapped = <String>[];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: WeekCellsGrid(
              cells: cells,
              open: cells.openCells,
              fieldEnabled: true,
              onToggleCell: tapped.add,
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(const ValueKey('cell-MONDAY|18:00')));
    expect(tapped, isEmpty);
  });

  testWidgets('editing shows 09:00 to 22:00 and reports the tapped cell', (tester) async {
    tester.view.physicalSize = const Size(900, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final cells = sample();
    final tapped = <String>[];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: WeekCellsGrid(
              cells: cells,
              open: cells.openCells,
              fieldEnabled: true,
              editing: true,
              onToggleCell: tapped.add,
            ),
          ),
        ),
      ),
    );

    expect(find.text('09:00'), findsOneWidget);
    expect(find.text('22:00'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('cell-WEDNESDAY|20:00')));
    expect(tapped, ['WEDNESDAY|20:00']);
  });

  testWidgets('tapping a day header reports the day and every hour shown', (tester) async {
    tester.view.physicalSize = const Size(900, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final cells = sample();
    String? day;
    List<String>? hours;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: WeekCellsGrid(
              cells: cells,
              open: cells.openCells,
              fieldEnabled: true,
              editing: true,
              onToggleDay: (d, h) {
                day = d;
                hours = h;
              },
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Lun'));

    expect(day, 'MONDAY');
    expect(hours, hasLength(14));
    expect(hours!.first, '09:00');
    expect(hours!.last, '22:00');
  });
}
