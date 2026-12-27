import 'package:orchedule_app/features/audit/presentation/audit_teams_section.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orchedule_app/features/audit/data/audit_api.dart';
import 'package:orchedule_app/features/audit/presentation/audit_controller.dart';
import 'package:orchedule_app/features/audit/presentation/audit_view.dart';

import 'audit_test_data.dart';

Future<void> _pump(
  WidgetTester tester,
  FakeAuditRepository repository, {
  String? seasonId = seasonA,
  ValueChanged<String>? onSeasonSelected,
}) async {
  tester.view.physicalSize = const Size(1400, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        auditRepositoryProvider.overrideWithValue(repository),
        auditSeasonOptionsProvider.overrideWith(
          (ref) async => const [AuditSeasonOption(id: seasonA, label: 'Temporada 2035 · Activa')],
        ),
      ],
      child: MaterialApp(
        home: Scaffold(
          body: AuditView(seasonId: seasonId, onSeasonSelected: onSeasonSelected ?? (_) {}),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('sin temporada invita a elegir una y no consulta el servidor', (tester) async {
    final repository = FakeAuditRepository((id, draft) async => sampleReport());

    await _pump(tester, repository, seasonId: null);

    expect(find.text('Elige una temporada para ver su auditoría.'), findsOneWidget);
    expect(repository.calls, isEmpty);
  });

  testWidgets('muestra el resumen, las reglas y los equipos con el peor tratado primero', (tester) async {
    final repository = FakeAuditRepository((id, draft) async => sampleReport());

    await _pump(tester, repository);

    expect(find.text('1 regla incumplida'), findsOneWidget);
    expect(find.text('Aceptable'), findsOneWidget);
    expect(find.text('Descanso mínimo entre partidos'), findsOneWidget);
    expect(find.text('Incumple · 3 incumplimientos de 6 comprobaciones'), findsOneWidget);
    expect(find.text('Equipo B: 10 h de descanso antes de la jornada 2 (mínimo 48 h).'), findsOneWidget);
    expect(find.text('… y 2 incumplimientos más'), findsOneWidget);
    expect(find.text('Puntuación 62,0 de 100 · 4 partidos'), findsOneWidget);

    final worst = tester.getTopLeft(find.descendant(of: find.byType(AuditTeamsSection), matching: find.text('Equipo B'))).dy;
    final best = tester.getTopLeft(find.descendant(of: find.byType(AuditTeamsSection), matching: find.text('Equipo A'))).dy;
    expect(worst, lessThan(best));
  });

  testWidgets('un error inicial muestra el mensaje y permite reintentar', (tester) async {
    var attempts = 0;
    final repository = FakeAuditRepository((id, draft) async {
      attempts++;
      if (attempts == 1) {
        final options = RequestOptions(path: '/x');
        throw DioException(
          requestOptions: options,
          response: Response<dynamic>(requestOptions: options, statusCode: 403),
        );
      }
      return sampleReport();
    });

    await _pump(tester, repository);

    expect(find.textContaining('administradores y organizadores'), findsOneWidget);

    await tester.tap(find.text('Reintentar'));
    await tester.pumpAndSettle();

    expect(find.text('Descanso mínimo entre partidos'), findsOneWidget);
    expect(repository.calls, hasLength(2));
  });

  testWidgets('el filtro de borradores vuelve a consultar con includeDraft activado', (tester) async {
    final repository = FakeAuditRepository(
      (id, draft) async => sampleReport(includesDraft: draft),
    );

    await _pump(tester, repository);
    await tester.tap(find.widgetWithText(FilterChip, 'Incluir borradores'));
    await tester.pumpAndSettle();

    expect(repository.calls.first.includeDraft, isFalse);
    expect(repository.calls.last.includeDraft, isTrue);
    expect(find.textContaining('incluye borradores'), findsOneWidget);
  });
}
