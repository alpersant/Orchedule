import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orchedule_app/core/theme/app_theme.dart';
import 'package:orchedule_app/features/season_rules/domain/season_rules.dart';
import 'package:orchedule_app/features/season_rules/domain/season_rules_repository.dart';
import 'package:orchedule_app/features/season_rules/presentation/season_rules_controller.dart';
import 'package:orchedule_app/features/season_rules/presentation/season_rules_page.dart';

class FakeRulesRepository implements SeasonRulesRepository {
  FakeRulesRepository(this.value, {this.error});

  RulesOverview value;
  final Object? error;
  final calls = <String>[];

  @override
  Future<RulesOverview> overview(String seasonId) async {
    if (error != null) {
      throw error!;
    }
    return value;
  }

  @override
  Future<void> saveDefaults(String seasonId,
      {required int restHours, required int matchesPerWeek}) async {
    calls.add('defaults:$restHours:$matchesPerWeek');
    value = RulesOverview(
      seasonId: seasonId,
      defaultMinRestHours: restHours,
      defaultMaxMatchesPerWeek: matchesPerWeek,
      canManage: value.canManage,
      teams: value.teams,
    );
  }

  @override
  Future<void> saveTeamRule(String seasonId, String teamId,
      {required int restHours, required int matchesPerWeek}) async {
    calls.add('team:$teamId:$restHours:$matchesPerWeek');
  }

  @override
  Future<void> removeTeamRule(String seasonId, String teamId) async {
    calls.add('remove:$teamId');
  }
}

RulesOverview overview({bool canManage = true}) => RulesOverview(
      seasonId: 's1',
      defaultMinRestHours: 48,
      defaultMaxMatchesPerWeek: 2,
      canManage: canManage,
      teams: const [
        TeamRuleEntry(
          teamId: 't1',
          teamName: 'Norte',
          minRestHours: 24,
          maxMatchesPerWeek: 1,
          overridden: true,
        ),
        TeamRuleEntry(
          teamId: 't2',
          teamName: 'Sur',
          minRestHours: 48,
          maxMatchesPerWeek: 2,
          overridden: false,
        ),
      ],
    );

Future<void> pumpPage(WidgetTester tester, FakeRulesRepository repository) async {
  tester.view.physicalSize = const Size(1000, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [seasonRulesRepositoryProvider.overrideWithValue(repository)],
      child: MaterialApp(
        theme: AppTheme.light(),
        home: const SeasonRulesPage(seasonId: 's1'),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

bool isDisabled(WidgetTester tester, String label) {
  final button = tester.widget<FilledButton>(
    find.ancestor(
      of: find.text(label),
      matching: find.byWidgetPredicate((widget) => widget is FilledButton),
    ),
  );
  return button.onPressed == null;
}

void main() {
  testWidgets('shows the season values and the rule of every team', (tester) async {
    await pumpPage(tester, FakeRulesRepository(overview()));

    expect(find.text('48'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.text('Descanso 24 h · máx. 1 por semana'), findsOneWidget);
    expect(find.text('Excepción'), findsOneWidget);
    expect(find.text('Usa los valores de la temporada'), findsOneWidget);
    expect(find.text('1 de 2 equipos tienen una excepción. Pulsa un equipo para crearla o cambiarla.'),
        findsOneWidget);
  });

  testWidgets('an out-of-range value is explained and cannot be saved', (tester) async {
    await pumpPage(tester, FakeRulesRepository(overview()));

    await tester.enterText(find.byType(TextFormField).first, '400');
    await tester.pump();

    expect(find.text('Introduce un número entre 0 y 336.'), findsOneWidget);
    expect(isDisabled(tester, 'Guardar reglas'), isTrue);
    expect(find.text('Sin guardar'), findsOneWidget);
  });

  testWidgets('saving sends both values and confirms', (tester) async {
    final repository = FakeRulesRepository(overview());
    await pumpPage(tester, repository);

    await tester.enterText(find.byType(TextFormField).first, '72');
    await tester.pump();
    expect(isDisabled(tester, 'Guardar reglas'), isFalse);

    await tester.tap(find.text('Guardar reglas'));
    await tester.pumpAndSettle();

    expect(repository.calls, ['defaults:72:2']);
    expect(find.text('Reglas guardadas.'), findsOneWidget);
    expect(find.text('Sin guardar'), findsNothing);
  });

  testWidgets('a preset chip fills the field', (tester) async {
    await pumpPage(tester, FakeRulesRepository(overview()));

    await tester.tap(find.byTooltip('Usar 24 horas').first);
    await tester.pump();

    expect(find.text('24'), findsOneWidget);
    expect(find.text('Sin guardar'), findsOneWidget);
  });

  testWidgets('people who cannot manage only read the rules', (tester) async {
    await pumpPage(tester, FakeRulesRepository(overview(canManage: false)));

    expect(find.text('Guardar reglas'), findsNothing);
    expect(find.text('Solo el organizador puede cambiar las reglas.'), findsOneWidget);
    expect(find.byTooltip('Acciones de Norte'), findsNothing);
  });

  testWidgets('removing an exception asks first and then calls the API', (tester) async {
    final repository = FakeRulesRepository(overview());
    await pumpPage(tester, repository);

    await tester.tap(find.byTooltip('Acciones de Norte'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Quitar excepción'));
    await tester.pumpAndSettle();

    expect(repository.calls, isEmpty);

    await tester.tap(find.widgetWithText(FilledButton, 'Quitar excepción'));
    await tester.pumpAndSettle();

    expect(repository.calls, ['remove:t1']);
  });

  testWidgets('a season without calendar points to the calendar', (tester) async {
    final notFound = DioException(
      requestOptions: RequestOptions(path: '/x'),
      response: Response<dynamic>(requestOptions: RequestOptions(path: '/x'), statusCode: 404),
    );

    await pumpPage(tester, FakeRulesRepository(overview(), error: notFound));

    expect(find.text('Esta temporada aún no tiene calendario'), findsOneWidget);
    expect(find.text('Ir al calendario'), findsOneWidget);
  });
}
