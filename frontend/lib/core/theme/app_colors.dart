import 'package:flutter/material.dart';

/// Section accents used to give each area of the product its own colour.
enum AppAccent { violet, teal, orange, pink, blue, green }

/// A background colour and the text/icon colour that sits on it (contrast >= 4.5:1, checked by tests).
@immutable
class AccentPair {
  const AccentPair(this.container, this.onContainer);

  final Color container;
  final Color onContainer;
}

const List<Color> _lightHeat = [
  Color(0xFFDBEAFE),
  Color(0xFF93C5FD),
  Color(0xFF3B82F6),
  Color(0xFF1D4ED8),
  Color(0xFF1E3A8A),
];

const List<Color> _darkHeat = [
  Color(0xFF172554),
  Color(0xFF1E40AF),
  Color(0xFF2563EB),
  Color(0xFF60A5FA),
  Color(0xFFBFDBFE),
];

/// Colours that Material's [ColorScheme] does not provide: section accents, status colours and the
/// five-step "heat" scale used by the fairness heatmap.
///
/// Colour is never the only signal: every use must also carry an icon or a text label.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.accents,
    required this.success,
    required this.warning,
    required this.info,
    this.heatScale = _lightHeat,
  });

  final Map<AppAccent, AccentPair> accents;
  final AccentPair success;
  final AccentPair warning;
  final AccentPair info;

  /// Five steps from "fewer" (1) to "more" (5).
  final List<Color> heatScale;

  static const AppColors light = AppColors(
    accents: {
      AppAccent.violet: AccentPair(Color(0xFFDBEAFE), Color(0xFF1E3A8A)),
      AppAccent.teal: AccentPair(Color(0xFFE2E8F0), Color(0xFF0F172A)),
      AppAccent.orange: AccentPair(Color(0xFFFEF3C7), Color(0xFF78350F)),
      AppAccent.pink: AccentPair(Color(0xFFDBEAFE), Color(0xFF1E3A8A)),
      AppAccent.blue: AccentPair(Color(0xFFDBEAFE), Color(0xFF1E3A8A)),
      AppAccent.green: AccentPair(Color(0xFFDCFCE7), Color(0xFF14532D)),
    },
    success: AccentPair(Color(0xFFDCFCE7), Color(0xFF14532D)),
    warning: AccentPair(Color(0xFFFEF3C7), Color(0xFF78350F)),
    info: AccentPair(Color(0xFFDBEAFE), Color(0xFF1E3A8A)),
    heatScale: _lightHeat,
  );

  static const AppColors dark = AppColors(
    accents: {
      AppAccent.violet: AccentPair(Color(0xFF1E3A8A), Color(0xFFDBEAFE)),
      AppAccent.teal: AccentPair(Color(0xFF243352), Color(0xFFE2E8F0)),
      AppAccent.orange: AccentPair(Color(0xFF4A3410), Color(0xFFFDE68A)),
      AppAccent.pink: AccentPair(Color(0xFF1E3A8A), Color(0xFFDBEAFE)),
      AppAccent.blue: AccentPair(Color(0xFF1E3A8A), Color(0xFFDBEAFE)),
      AppAccent.green: AccentPair(Color(0xFF12361F), Color(0xFF86EFAC)),
    },
    success: AccentPair(Color(0xFF12361F), Color(0xFF86EFAC)),
    warning: AccentPair(Color(0xFF4A3410), Color(0xFFFDE68A)),
    info: AccentPair(Color(0xFF1E3A8A), Color(0xFFDBEAFE)),
    heatScale: _darkHeat,
  );

  /// Returns the extension of the current theme, falling back to the light palette in plain themes.
  static AppColors of(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<AppColors>() ??
        (theme.brightness == Brightness.dark ? dark : light);
  }

  AccentPair accent(AppAccent accent) => accents[accent]!;

  /// Background of a heat step, from 1 (fewer) to 5 (more).
  Color heatColor(int level) => heatScale[_heatIndex(level)];

  /// Text colour with the best contrast on the given heat step.
  Color onHeat(int level) {
    final background = heatColor(level);
    const ink = Color(0xFF0F172A);
    const paper = Color(0xFFFFFFFF);
    return _contrast(background, ink) >= _contrast(background, paper) ? ink : paper;
  }

  static int _heatIndex(int level) => (level < 1 ? 1 : (level > 5 ? 5 : level)) - 1;

  static double _contrast(Color a, Color b) {
    final la = a.computeLuminance();
    final lb = b.computeLuminance();
    final hi = la > lb ? la : lb;
    final lo = la > lb ? lb : la;
    return (hi + 0.05) / (lo + 0.05);
  }

  @override
  AppColors copyWith({
    Map<AppAccent, AccentPair>? accents,
    AccentPair? success,
    AccentPair? warning,
    AccentPair? info,
    List<Color>? heatScale,
  }) {
    return AppColors(
      accents: accents ?? this.accents,
      success: success ?? this.success,
      warning: warning ?? this.warning,
      info: info ?? this.info,
      heatScale: heatScale ?? this.heatScale,
    );
  }

  @override
  AppColors lerp(ThemeExtension<AppColors>? other, double t) {
    if (other is! AppColors) {
      return this;
    }
    return t < 0.5 ? this : other;
  }
}

