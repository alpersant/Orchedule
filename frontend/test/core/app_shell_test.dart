import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../lib/core/layout/app_shell.dart';
import '../../lib/core/layout/selected_season.dart';
import '../../lib/features/seasons/domain/season.dart';

Future<void> _pump(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        seasonChoicesProvider.overrideWith((ref) async => <Season>[]),
      ],
      child: const MaterialApp(
        home: AppShell(currentPath: '/', child: Placeholder()),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('wide windows show the side panel with the season prompt', (tester) async {
    await _pump(tester, const Size(1280, 800));

    expect(find.text('Orchedule'), findsOneWidget);
    expect(find.text('Inicio'), findsOneWidget);
    expect(find.text('Crear tu primera temporada'), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('phones show the bottom bar instead of the side panel', (tester) async {
    await _pump(tester, const Size(390, 800));

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('Orchedule'), findsNothing);

    await tester.pumpWidget(const SizedBox());
  });
}
