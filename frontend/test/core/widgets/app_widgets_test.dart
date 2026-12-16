import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orchedule_app/core/theme/app_colors.dart';
import 'package:orchedule_app/core/theme/app_theme.dart';
import 'package:orchedule_app/core/widgets/app_list_body.dart';
import 'package:orchedule_app/core/widgets/app_list_card.dart';
import 'package:orchedule_app/core/widgets/app_pager.dart';
import 'package:orchedule_app/core/widgets/app_search_field.dart';
import 'package:orchedule_app/core/widgets/app_status_chip.dart';

Widget host(Widget child) => MaterialApp(
      theme: AppTheme.light(),
      home: Scaffold(body: child),
    );

void main() {
  testWidgets('AppListCard shows its content and reports taps and selection', (tester) async {
    var taps = 0;
    bool? selection;

    await tester.pumpWidget(
      host(
        AppListCard(
          accent: AppAccent.teal,
          icon: Icons.groups,
          title: 'Equipo Norte',
          subtitle: 'Madrid',
          chips: const [AppStatusChip(label: 'Activo', icon: Icons.check, tone: AppTone.success)],
          onTap: () => taps++,
          onSelectionChanged: (value) => selection = value,
        ),
      ),
    );

    expect(find.text('Equipo Norte'), findsOneWidget);
    expect(find.text('Madrid'), findsOneWidget);
    expect(find.text('Activo'), findsOneWidget);

    await tester.tap(find.text('Equipo Norte'));
    expect(taps, 1);

    await tester.tap(find.byType(Checkbox));
    expect(selection, isTrue);
  });

  testWidgets('AppSearchField trims the text, searches on submit, and clears', (tester) async {
    final searches = <String>[];

    await tester.pumpWidget(host(AppSearchField(label: 'Buscar equipo', onSearch: searches.add)));

    expect(find.byTooltip('Borrar búsqueda'), findsNothing);

    await tester.enterText(find.byType(TextField), '  norte ');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    expect(searches, ['norte']);

    await tester.pump();
    await tester.tap(find.byTooltip('Borrar búsqueda'));
    await tester.pump();

    expect(searches.last, '');
    expect(find.byTooltip('Borrar búsqueda'), findsNothing);
  });

  testWidgets('AppPager disables previous on the first page and moves forward', (tester) async {
    int? requested;

    await tester.pumpWidget(
      host(
        AppPager(
          page: 0,
          totalPages: 3,
          totalElements: 45,
          loading: false,
          onPage: (page) => requested = page,
        ),
      ),
    );

    expect(find.text('Página 1 de 3 · 45 resultados'), findsOneWidget);

    await tester.tap(find.byTooltip('Página anterior'));
    expect(requested, isNull);

    await tester.tap(find.byTooltip('Página siguiente'));
    expect(requested, 1);
  });

  testWidgets('AppPager is hidden when there is nothing to page', (tester) async {
    await tester.pumpWidget(
      host(AppPager(page: 0, totalPages: 0, loading: false, onPage: (_) {})),
    );

    expect(find.byType(IconButton), findsNothing);
  });

  Widget body({
    List<String> items = const [],
    bool loading = false,
    String? error,
    String search = '',
    VoidCallback? onRetry,
    VoidCallback? onClear,
    VoidCallback? onCreate,
  }) {
    return host(
      AppListBody<String>(
        items: items,
        loading: loading,
        error: error,
        search: search,
        onRetry: onRetry ?? () {},
        onClearSearch: onClear ?? () {},
        itemBuilder: (_, item) => Text(item),
        emptyIcon: Icons.groups_outlined,
        emptyTitle: 'Aún no hay equipos',
        emptyMessage: 'Crea el primero.',
        emptyActionLabel: 'Crear equipo',
        onEmptyAction: onCreate,
      ),
    );
  }

  testWidgets('AppListBody renders the empty state with its action', (tester) async {
    var created = false;
    await tester.pumpWidget(body(onCreate: () => created = true));

    expect(find.text('Aún no hay equipos'), findsOneWidget);
    await tester.tap(find.text('Crear equipo'));
    expect(created, isTrue);
  });

  testWidgets('AppListBody distinguishes "no results" from "nothing created"', (tester) async {
    var cleared = false;
    await tester.pumpWidget(body(search: 'zzz', onClear: () => cleared = true));

    expect(find.text('Sin resultados'), findsOneWidget);
    expect(find.text('Aún no hay equipos'), findsNothing);

    await tester.tap(find.text('Quitar búsqueda'));
    expect(cleared, isTrue);
  });

  testWidgets('AppListBody shows the error with a retry action', (tester) async {
    var retried = false;
    await tester.pumpWidget(body(error: 'Sin conexión', onRetry: () => retried = true));

    expect(find.text('Sin conexión'), findsOneWidget);
    await tester.tap(find.text('Reintentar'));
    expect(retried, isTrue);
  });

  testWidgets('AppListBody lists the items', (tester) async {
    await tester.pumpWidget(body(items: ['Uno', 'Dos']));

    expect(find.text('Uno'), findsOneWidget);
    expect(find.text('Dos'), findsOneWidget);
  });
}
