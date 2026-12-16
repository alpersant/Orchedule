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

/// Colours that Material's [ColorScheme] does not provide: playful section accents and status colours.
///
/// Colour is never the only signal: every use must also carry an icon or a text label.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.accents,
    required this.success,
    required this.warning,
    required this.info,
  });

  final Map<AppAccent, AccentPair> accents;
  final AccentPair success;
  final AccentPair warning;
  final AccentPair info;

  static const AppColors light = AppColors(
    accents: {
      AppAccent.violet: AccentPair(Color(0xFFE9DDFF), Color(0xFF22005D)),
      AppAccent.teal: AccentPair(Color(0xFFBDF0E6), Color(0xFF00201B)),
      AppAccent.orange: AccentPair(Color(0xFFFFDCC2), Color(0xFF3A1A00)),
      AppAccent.pink: AccentPair(Color(0xFFFFD8EA), Color(0xFF3E001D)),
      AppAccent.blue: AccentPair(Color(0xFFD3E4FF), Color(0xFF001C3A)),
      AppAccent.green: AccentPair(Color(0xFFC5F0C0), Color(0xFF002106)),
    },
    success: AccentPair(Color(0xFFC8F0CF), Color(0xFF00210B)),
    warning: AccentPair(Color(0xFFFFE08A), Color(0xFF3A2A00)),
    info: AccentPair(Color(0xFFD3E4FF), Color(0xFF001C3A)),
  );

  static const AppColors dark = AppColors(
    accents: {
      AppAccent.violet: AccentPair(Color(0xFF4F378B), Color(0xFFEADDFF)),
      AppAccent.teal: AccentPair(Color(0xFF00504A), Color(0xFFA4F1E6)),
      AppAccent.orange: AccentPair(Color(0xFF6B3A00), Color(0xFFFFDCC2)),
      AppAccent.pink: AccentPair(Color(0xFF7A2A52), Color(0xFFFFD8EA)),
      AppAccent.blue: AccentPair(Color(0xFF1F4E85), Color(0xFFD3E4FF)),
      AppAccent.green: AccentPair(Color(0xFF1E5A2A), Color(0xFFC5F0C0)),
    },
    success: AccentPair(Color(0xFF1E5A2A), Color(0xFFC8F0CF)),
    warning: AccentPair(Color(0xFF6B5200), Color(0xFFFFE08A)),
    info: AccentPair(Color(0xFF1F4E85), Color(0xFFD3E4FF)),
  );

  /// Returns the extension of the current theme, falling back to the light palette in plain themes.
  static AppColors of(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<AppColors>() ??
        (theme.brightness == Brightness.dark ? dark : light);
  }

  AccentPair accent(AppAccent accent) => accents[accent]!;

  @override
  AppColors copyWith({
    Map<AppAccent, AccentPair>? accents,
    AccentPair? success,
    AccentPair? warning,
    AccentPair? info,
  }) {
    return AppColors(
      accents: accents ?? this.accents,
      success: success ?? this.success,
      warning: warning ?? this.warning,
      info: info ?? this.info,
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
