import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orchedule_app/core/theme/app_theme.dart';
import 'package:orchedule_app/features/audit/domain/audit_report.dart';
import 'package:orchedule_app/features/audit/presentation/audit_labels.dart';

double contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  final themes = {
    'light': AppTheme.light().colorScheme,
    'dark': AppTheme.dark().colorScheme,
    'light high contrast': AppTheme.light(highContrast: true).colorScheme,
    'dark high contrast': AppTheme.dark(highContrast: true).colorScheme,
  };

  for (final entry in themes.entries) {
    test('audit status colours are readable on cards in the ${entry.key} theme', () {
      final scheme = entry.value;
      final background = scheme.surfaceContainerLow;

      final colors = <String, Color>{
        for (final status in AuditRuleStatus.values)
          'rule ${status.name}': statusColor(status, scheme),
        for (final rating in FairnessRating.values)
          'rating ${rating.name}': ratingColor(rating, scheme),
        'score 90': scoreColor(90, scheme),
        'score 75': scoreColor(75, scheme),
        'score 60': scoreColor(60, scheme),
        'score 10': scoreColor(10, scheme),
        'score none': scoreColor(null, scheme),
      };

      for (final color in colors.entries) {
        expect(
          contrast(color.value, background),
          greaterThanOrEqualTo(4.5),
          reason: color.key,
        );
      }
    });
  }
}
