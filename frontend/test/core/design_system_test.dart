import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../lib/core/theme/app_colors.dart';
import '../../lib/core/theme/app_theme.dart';
import '../../lib/core/widgets/choice_badge.dart';

double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  for (final entry in {'light': AppTheme.light(), 'dark': AppTheme.dark()}.entries) {
    test('${entry.key} scheme pairs reach WCAG AA', () {
      final s = entry.value.colorScheme;
      final pairs = <String, (Color, Color)>{
        'primary': (s.primary, s.onPrimary),
        'primaryContainer': (s.primaryContainer, s.onPrimaryContainer),
        'secondary': (s.secondary, s.onSecondary),
        'secondaryContainer': (s.secondaryContainer, s.onSecondaryContainer),
        'tertiary': (s.tertiary, s.onTertiary),
        'tertiaryContainer': (s.tertiaryContainer, s.onTertiaryContainer),
        'error': (s.error, s.onError),
        'errorContainer': (s.errorContainer, s.onErrorContainer),
        'surface': (s.surface, s.onSurface),
        'surfaceVariantText': (s.surface, s.onSurfaceVariant),
        'cardText': (s.surfaceContainerLow, s.onSurface),
        'cardLink': (s.surfaceContainerLow, s.primary),
      };

      pairs.forEach((name, pair) {
        expect(_contrast(pair.$1, pair.$2), greaterThanOrEqualTo(4.5), reason: name);
      });
    });
  }

  test('heat scale text is always readable', () {
    for (final colors in [AppColors.light, AppColors.dark]) {
      for (var level = 1; level <= 5; level++) {
        expect(
          _contrast(colors.heatColor(level), colors.onHeat(level)),
          greaterThanOrEqualTo(4.5),
          reason: 'level $level',
        );
      }
    }
  });

  testWidgets('choice badges carry icon and label, not only colour', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: const Scaffold(
          body: Column(
            children: [
              ChoiceBadge(choice: Choice.first),
              ChoiceBadge(choice: Choice.second),
              ChoiceBadge(choice: Choice.blocked, compact: true),
            ],
          ),
        ),
      ),
    );

    expect(find.text('Primera'), findsOneWidget);
    expect(find.text('Segunda'), findsOneWidget);
    expect(find.text('Bloqueada'), findsOneWidget);
    expect(find.byIcon(Icons.star_outline), findsOneWidget);
    expect(find.byIcon(Icons.schedule), findsOneWidget);
    expect(find.byIcon(Icons.block), findsOneWidget);
  });
}
