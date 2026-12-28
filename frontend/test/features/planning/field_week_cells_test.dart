import 'package:flutter_test/flutter_test.dart';

import '../../../lib/features/planning/domain/field_week_cells.dart';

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
  test('parses the general opening, the open cells and the overrides', () {
    final cells = sample();

    expect(cells.fieldName, 'Campo A');
    expect(cells.baseHours, {'18:00', '19:00'});
    expect(cells.openCells, contains('SATURDAY|10:00'));
    expect(cells.openCells, hasLength(4));
    expect(cells.overrides['TUESDAY|19:00'], isFalse);
    expect(cells.overrides['SATURDAY|10:00'], isTrue);
    expect(cells.hasChanges, isTrue);
  });

  test('each cell has one of four states', () {
    final cells = sample();
    final open = cells.openCells;

    expect(weekCellState(cells, open, 'MONDAY', '18:00'), WeekCellState.baseOpen);
    expect(weekCellState(cells, open, 'SATURDAY', '10:00'), WeekCellState.extraOpen);
    expect(weekCellState(cells, open, 'TUESDAY', '19:00'), WeekCellState.closedThisWeek);
    expect(weekCellState(cells, open, 'FRIDAY', '20:00'), WeekCellState.closed);
  });

  test('toggling a cell and toggling it back leaves the draft clean', () {
    final draft = WeekCellsDraft(sample());

    expect(draft.dirty, isFalse);
    draft.toggle('MONDAY|18:00');
    expect(draft.dirty, isTrue);
    expect(draft.open, isNot(contains('MONDAY|18:00')));
    draft.toggle('MONDAY|18:00');
    expect(draft.dirty, isFalse);
  });

  test('a whole day closes when it is fully open and opens otherwise', () {
    final draft = WeekCellsDraft(sample());
    const hours = ['18:00', '19:00'];

    draft.toggleDay('MONDAY', hours);
    expect(draft.open, isNot(contains('MONDAY|18:00')));
    expect(draft.open, isNot(contains('MONDAY|19:00')));

    draft.toggleDay('TUESDAY', hours);
    expect(draft.open, containsAll(['TUESDAY|18:00', 'TUESDAY|19:00']));
  });

  test('a whole hour opens on every listed day when it is not open on all of them', () {
    final draft = WeekCellsDraft(sample());

    draft.toggleHour('19:00', ['MONDAY', 'TUESDAY', 'WEDNESDAY']);

    expect(draft.open, containsAll(['MONDAY|19:00', 'TUESDAY|19:00', 'WEDNESDAY|19:00']));
  });

  test('discarding restores the saved cells and the general opening is the base rectangle', () {
    final draft = WeekCellsDraft(sample());

    draft.toggle('MONDAY|18:00');
    draft.discard();
    expect(draft.dirty, isFalse);

    draft.useGeneralOpening();
    expect(draft.open, {'MONDAY|18:00', 'MONDAY|19:00', 'TUESDAY|18:00', 'TUESDAY|19:00'});
    expect(draft.dirty, isTrue);
  });
}
