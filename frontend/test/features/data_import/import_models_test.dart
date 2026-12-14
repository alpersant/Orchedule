import 'package:flutter_test/flutter_test.dart';
import 'package:orchedule_app/features/data_import/domain/import_kind.dart';
import 'package:orchedule_app/features/data_import/domain/import_models.dart';

void main() {
  test('parses a preview with errors for teams and fields', () {
    final preview = ImportPreview.fromJson({
      'sha256': 'abc',
      'count': 2,
      'valid': false,
      'rows': [
        {'line': 2, 'name': 'Norte', 'errors': <String>[]},
        {'line': 3, 'name': '', 'errors': ['Nombre obligatorio']},
      ],
    });

    expect(preview.valid, isFalse);
    expect(preview.errorRows, 1);
    expect(preview.rows.first.label, 'Norte');
    expect(preview.rows.last.hasErrors, isTrue);
  });

  test('parses preference rows that use the team key and the replacing flag', () {
    final preview = ImportPreview.fromJson({
      'sha256': 'abc',
      'count': 1,
      'valid': true,
      'replaceExisting': true,
      'rows': [
        {'line': 2, 'team': 'Equipo Norte', 'replacing': true, 'errors': <String>[]},
      ],
    });

    expect(preview.rows.single.label, 'Equipo Norte');
    expect(preview.rows.single.replacing, isTrue);
  });

  test('parses results with and without replaced count', () {
    expect(ImportResult.fromJson({'created': 3}).replaced, 0);
    expect(ImportResult.fromJson({'created': 1, 'replaced': 2}).replaced, 2);
  });

  test('unknown slugs fall back to teams and only some kinds need a target', () {
    expect(ImportKind.fromSlug('nope'), ImportKind.teams);
    expect(ImportKind.fromSlug('fields'), ImportKind.fields);
    expect(ImportKind.teams.needsTarget, isFalse);
    expect(ImportKind.fields.needsTarget, isTrue);
    expect(ImportKind.preferences.supportsReplace, isTrue);
  });

  test('templates start with the exact header expected by the backend', () {
    expect(ImportKind.teams.templateCsv.startsWith('name\n'), isTrue);
    expect(ImportKind.fields.templateCsv.startsWith('name\n'), isTrue);
    expect(
      ImportKind.preferences.templateCsv.startsWith(
        'team,restriction_type,excluded_day,excluded_hour,days_first,days_second,hours_first,hours_second\n',
      ),
      isTrue,
    );
  });
}
