import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orchedule_app/core/theme/app_theme.dart';
import 'package:orchedule_app/features/schedules/presentation/schedules_page.dart';
import 'package:orchedule_app/features/seasons/domain/season.dart';
import 'package:orchedule_app/features/seasons/domain/season_repository.dart';
import 'package:orchedule_app/features/seasons/presentation/seasons_controller.dart';

class _FakeSeasonRepository implements SeasonRepository {
  _FakeSeasonRepository(this.items);

  final List<Season> items;

  @override
  Future<SeasonPage> search({
    required int page,
    String? competitionId,
    String? search,
    SeasonStatus? status,
  }) async {
    return SeasonPage(items, 0, 1, items.length);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Season season(String id, String name, SeasonStatus status) => Season(
      id: id,
      competitionId: 'c1',
      name: name,
      startDate: DateTime(2026, 9, 1),
      endDate: DateTime(2027, 6, 30),
      status: status,
      active: status == SeasonStatus.active,
    );

void main() {
  testWidgets('lists seasons with their status and offers the per-season shortcuts', (tester) async {
    tester.view.physicalSize = const Size(1000, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repository = _FakeSeasonRepository([
      season('s1', 'Temporada 2026/2027', SeasonStatus.active),
      season('s2', 'Temporada 2025/2026', SeasonStatus.closed),
    ]);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          seasonsProvider.overrideWith(
            (ref) => SeasonsController(repository)..load(),
          ),
        ],
        child: MaterialApp(theme: AppTheme.light(), home: const SchedulesPage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Temporada 2026/2027'), findsOneWidget);
    expect(find.text('Temporada 2025/2026'), findsOneWidget);
    expect(find.text('Activa'), findsOneWidget);
    expect(find.text('Cerrada'), findsOneWidget);

    await tester.tap(find.byTooltip('Acciones de la temporada').first);
    await tester.pumpAndSettle();

    expect(find.text('Abrir calendario'), findsOneWidget);
    expect(find.text('Preparar jornada'), findsOneWidget);
    expect(find.text('Ver auditoría'), findsOneWidget);
  });
}
