import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../lib/core/theme/app_theme.dart';
import '../../../lib/features/teams/domain/preference_draft.dart';
import '../../../lib/features/teams/presentation/team_preferences_editor.dart';

Future<void> _pump(
  WidgetTester tester,
  Future<void> Function(PreferenceDraft draft) onSave,
) async {
  tester.view.physicalSize = const Size(1200, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      home: Scaffold(
        body: TeamPreferencesEditor(
          teamName: 'Equipo Norte',
          competitionName: 'Liga 2027',
          initial: PreferenceDraft.fresh(
            days: const ['MONDAY', 'TUESDAY', 'WEDNESDAY', 'THURSDAY', 'FRIDAY'],
            hours: const ['H18_00', 'H19_00', 'H20_00', 'H21_00', 'H22_00'],
          ),
          onSave: onSave,
        ),
      ),
    ),
  );
}

FilledButton _saveButton(WidgetTester tester) => tester.widget<FilledButton>(
      find.byWidgetPredicate((w) => w is FilledButton),
    );

void main() {
  testWidgets('saving is offered only after excluding one option', (tester) async {
    PreferenceDraft? sent;
    await _pump(tester, (draft) async => sent = draft);

    expect(find.text('Equipo Norte'), findsOneWidget);
    expect(find.text('Lunes'), findsOneWidget);
    expect(find.text('18:00'), findsOneWidget);
    expect(find.text('Corrige 1 comprobación para poder guardar.'), findsOneWidget);
    expect(_saveButton(tester).onPressed, isNull);

    await tester.tap(find.text('Excluir').last);
    await tester.pumpAndSettle();

    expect(find.text('Todo en orden. Puedes guardar.'), findsOneWidget);
    expect(_saveButton(tester).onPressed, isNotNull);

    await tester.tap(find.text('Guardar preferencias'));
    await tester.pumpAndSettle();

    expect(sent?.excludedHour, 'H22_00');
    expect(find.text('Preferencias guardadas.'), findsOneWidget);
  });

  testWidgets('a refused save shows the server message', (tester) async {
    await _pump(tester, (draft) async => throw const PreferenceSaveException('Competición cerrada.'));

    await tester.tap(find.text('Excluir').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Guardar preferencias'));
    await tester.pumpAndSettle();

    expect(find.text('Competición cerrada.'), findsOneWidget);
  });
}
