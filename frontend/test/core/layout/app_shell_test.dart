import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orchedule_app/core/layout/app_destinations.dart';
import 'package:orchedule_app/core/layout/app_shell.dart';
import 'package:orchedule_app/core/theme/app_theme.dart';

Future<void> pumpShell(WidgetTester tester, Size size, {String path = '/'}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp(
        theme: AppTheme.light(),
        home: AppShell(currentPath: path, child: const SizedBox.expand()),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('phones get a bottom bar with five items and a "Más" sheet', (tester) async {
    await pumpShell(tester, const Size(400, 800));

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byType(NavigationDestination), findsNWidgets(5));
    expect(find.text('Auditoría'), findsNothing);

    await tester.tap(find.text('Más'));
    await tester.pumpAndSettle();

    expect(find.text('Auditoría'), findsOneWidget);
    expect(find.text('Importar datos'), findsOneWidget);
    expect(find.text('Cerrar sesión'), findsOneWidget);
  });

  testWidgets('medium windows use the side panel with icons and labels', (tester) async {
    await pumpShell(tester, const Size(800, 900));

    expect(find.byType(NavigationBar), findsNothing);
    expect(find.text('Calendarios'), findsOneWidget);
    expect(find.text('Configurar'), findsNothing);
  });

  testWidgets('large windows group the side panel by workflow stage', (tester) async {
    await pumpShell(tester, const Size(1400, 900));

    expect(find.byType(NavigationBar), findsNothing);
    expect(find.text('Configurar'), findsOneWidget);
    expect(find.text('Planificar'), findsOneWidget);
    expect(find.text('Importar datos'), findsOneWidget);
  });

  test('nested routes keep their parent destination selected', () {
    expect(AppDestination.match('/')?.label, 'Inicio');
    expect(AppDestination.match('/seasons')?.label, 'Temporadas');
    expect(AppDestination.match('/seasons?competitionId=1')?.label, 'Temporadas');
    expect(AppDestination.match('/seasons/abc/availability')?.label, 'Temporadas');
    expect(AppDestination.match('/import?kind=teams')?.label, 'Importar datos');
    expect(AppDestination.match('/unknown'), isNull);
  });

  test('the bottom bar respects the Material limit of five destinations', () {
    expect(AppDestination.compactBar.length + 1, lessThanOrEqualTo(5));
    expect(
      AppDestination.compactBar.length + AppDestination.overflow.length,
      AppDestination.all.length,
    );
  });
}
