import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orchedule_app/core/theme/app_theme.dart';
import 'package:orchedule_app/features/planning/presentation/planning_game_card.dart';

Widget host(Widget child) => MaterialApp(
      theme: AppTheme.light(),
      home: Scaffold(body: SingleChildScrollView(child: child)),
    );

void main() {
  testWidgets('a confirmed match shows its status, details, and only the unconfirm action', (tester) async {
    var unconfirmed = false;

    await tester.pumpWidget(
      host(
        PlanningGameCard(
          home: 'Norte',
          away: 'Sur',
          confirmed: true,
          deferred: false,
          hasStart: true,
          hasField: true,
          busy: false,
          when: 'Sábado 12/09 · 18:00',
          where: 'Campo 1 · Polideportivo',
          onUnconfirm: () => unconfirmed = true,
        ),
      ),
    );

    expect(find.text('Norte — Sur'), findsOneWidget);
    expect(find.text('Confirmado'), findsOneWidget);
    expect(find.text('Sábado 12/09 · 18:00'), findsOneWidget);
    expect(find.text('Campo 1 · Polideportivo'), findsOneWidget);
    expect(find.text('Confirmar este partido'), findsNothing);

    await tester.tap(find.text('Retirar confirmación'));
    expect(unconfirmed, isTrue);
  });

  testWidgets('a match without schedule is flagged and offers to assign or defer it', (tester) async {
    var deferred = false;

    await tester.pumpWidget(
      host(
        PlanningGameCard(
          home: 'Norte',
          away: 'Sur',
          confirmed: false,
          deferred: false,
          hasStart: false,
          hasField: false,
          busy: false,
          editLabel: 'Asignar fecha y hora',
          notes: const ['No hay campos libres.'],
          onEdit: () {},
          onPending: () => deferred = true,
        ),
      ),
    );

    expect(find.text('Sin horario'), findsOneWidget);
    expect(find.text('No hay campos libres.'), findsOneWidget);
    expect(find.text('Asignar fecha y hora'), findsOneWidget);

    await tester.tap(find.text('Dejar pendiente y continuar'));
    expect(deferred, isTrue);
  });

  testWidgets('actions are disabled while another operation is running', (tester) async {
    var taps = 0;

    await tester.pumpWidget(
      host(
        PlanningGameCard(
          home: 'Norte',
          away: 'Sur',
          confirmed: false,
          deferred: false,
          hasStart: true,
          hasField: true,
          busy: true,
          onConfirm: () => taps++,
        ),
      ),
    );

    await tester.tap(find.text('Confirmar este partido'), warnIfMissed: false);
    expect(taps, 0);
    expect(find.text('Asignado · pendiente de confirmar'), findsOneWidget);
  });
}
