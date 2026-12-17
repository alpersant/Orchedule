import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orchedule_app/core/theme/app_theme.dart';
import 'package:orchedule_app/features/dashboard/data/dashboard_summary.dart';
import 'package:orchedule_app/features/dashboard/presentation/dashboard_page.dart';

void main() {
  testWidgets('shows totals, progress, and a single highlighted next step', (tester) async {
    tester.view.physicalSize = const Size(1000, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dashboardSummaryProvider.overrideWith(
            (ref) async => const DashboardSummary(
              competitions: 1,
              seasons: 0,
              teams: 5,
              venues: 2,
            ),
          ),
        ],
        child: MaterialApp(theme: AppTheme.light(), home: const DashboardPage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('3 de 4 pasos básicos completados'), findsOneWidget);
    expect(find.text('Hacer ahora'), findsOneWidget);
    expect(find.text('5'), findsOneWidget);
    expect(find.text('Primeros pasos'), findsOneWidget);
  });

  testWidgets('warns when totals cannot be loaded', (tester) async {
    tester.view.physicalSize = const Size(1000, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dashboardSummaryProvider.overrideWith((ref) async => const DashboardSummary()),
        ],
        child: MaterialApp(theme: AppTheme.light(), home: const DashboardPage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('No se han podido cargar todos los datos.'), findsOneWidget);
  });
}
