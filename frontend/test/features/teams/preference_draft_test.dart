import 'package:flutter_test/flutter_test.dart';

import '../../../lib/features/teams/domain/preference_draft.dart';

const _days = ['MONDAY', 'TUESDAY', 'WEDNESDAY', 'THURSDAY', 'FRIDAY'];
const _hours = ['H18_00', 'H19_00', 'H20_00', 'H21_00', 'H22_00'];

PreferenceDraft _fresh() => PreferenceDraft.fresh(days: _days, hours: _hours);

void main() {
  test('a fresh draft needs an exclusion before it can be saved', () {
    final draft = _fresh();

    expect(draft.valid, isFalse);
    expect(draft.checks.first.ok, isFalse);
  });

  test('excluding one hour makes a draft with enough first days valid', () {
    final draft = _fresh().withHour('H22_00', Pref.excluded);

    expect(draft.valid, isTrue);
    expect(draft.excludedHour, 'H22_00');
    expect(draft.toRequest('c1')['restrictionType'], 'EXCLUDED_HOUR');
  });

  test('excluding a day also asks for four first hours', () {
    var draft = _fresh().withDay('FRIDAY', Pref.excluded);
    expect(draft.valid, isTrue);

    draft = draft.withHour('H18_00', Pref.second).withHour('H19_00', Pref.second);
    expect(draft.valid, isFalse);
    expect(draft.checks.last.detail, '3 de 4');
  });

  test('only one option can be excluded at a time', () {
    final draft = _fresh().withDay('FRIDAY', Pref.excluded).withHour('H22_00', Pref.excluded);

    expect(draft.excludedDay, isNull);
    expect(draft.days['FRIDAY'], Pref.first);
    expect(draft.excludedHour, 'H22_00');
  });

  test('fewer than three first days is refused', () {
    final draft = _fresh()
        .withHour('H22_00', Pref.excluded)
        .withDay('MONDAY', Pref.second)
        .withDay('TUESDAY', Pref.second)
        .withDay('WEDNESDAY', Pref.second);

    expect(draft.firstDays, 2);
    expect(draft.valid, isFalse);
  });

  test('the request leaves the excluded option out', () {
    final request = _fresh()
        .withDay('FRIDAY', Pref.excluded)
        .withHour('H22_00', Pref.second)
        .toRequest('c1');

    expect(request['excludedDay'], 'FRIDAY');
    expect(request['excludedHour'], isNull);
    expect((request['dayPreferences'] as List).length, 4);
    expect((request['timePreferences'] as List).last, {'hour': 'H22_00', 'priority': 'SECOND'});
  });

  test('saved answers come back as the same draft', () {
    final original = _fresh().withHour('H22_00', Pref.excluded).withDay('FRIDAY', Pref.second);
    final request = original.toRequest('c1');

    Map<String, String> priorities(List rows, String key) =>
        {for (final row in rows) (row as Map)[key] as String: row['priority'] as String};

    final restored = PreferenceDraft.fromSaved(
      days: _days,
      hours: _hours,
      dayPriorities: priorities(request['dayPreferences'] as List, 'day'),
      hourPriorities: priorities(request['timePreferences'] as List, 'hour'),
      excludedDay: request['excludedDay'] as String?,
      excludedHour: request['excludedHour'] as String?,
    );

    expect(restored.sameAs(original), isTrue);
  });
}
