import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orchedule_app/core/theme/app_colors.dart';
import 'package:orchedule_app/core/theme/app_theme.dart';

double contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  final themes = <String, ThemeData>{
    'light': AppTheme.light(),
    'dark': AppTheme.dark(),
    'light high contrast': AppTheme.light(highContrast: true),
    'dark high contrast': AppTheme.dark(highContrast: true),
  };

  for (final entry in themes.entries) {
    test('colour roles of the ${entry.key} theme keep 4.5:1 contrast (WCAG AA)', () {
      final s = entry.value.colorScheme;
      final pairs = <String, List<Color>>{
        'primary': [s.primary, s.onPrimary],
        'secondary': [s.secondary, s.onSecondary],
        'tertiary': [s.tertiary, s.onTertiary],
        'error': [s.error, s.onError],
        'primaryContainer': [s.primaryContainer, s.onPrimaryContainer],
        'secondaryContainer': [s.secondaryContainer, s.onSecondaryContainer],
        'tertiaryContainer': [s.tertiaryContainer, s.onTertiaryContainer],
        'errorContainer': [s.errorContainer, s.onErrorContainer],
        'surface': [s.surface, s.onSurface],
        'surfaceContainerLow': [s.surfaceContainerLow, s.onSurface],
        'surfaceVariant text': [s.surfaceContainerHighest, s.onSurfaceVariant],
      };

      for (final pair in pairs.entries) {
        expect(
          contrast(pair.value[0], pair.value[1]),
          greaterThanOrEqualTo(4.5),
          reason: pair.key,
        );
      }
    });

    test('accent and status colours of the ${entry.key} theme keep 4.5:1 contrast', () {
      final colors = entry.value.extension<AppColors>()!;
      final pairs = <String, AccentPair>{
        for (final accent in colors.accents.entries) accent.key.name: accent.value,
        'success': colors.success,
        'warning': colors.warning,
        'info': colors.info,
      };

      for (final pair in pairs.entries) {
        expect(
          contrast(pair.value.container, pair.value.onContainer),
          greaterThanOrEqualTo(4.5),
          reason: pair.key,
        );
      }
    });
  }

  test('interactive targets are padded to the platform minimum', () {
    expect(AppTheme.light().materialTapTargetSize, MaterialTapTargetSize.padded);
  });
}
