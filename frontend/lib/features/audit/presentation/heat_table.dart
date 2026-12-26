import 'package:flutter/material.dart';

/// Table of counts where each cell is shaded by how large the figure is compared with the rest.
///
/// The number is always written in the cell, so colour is never the only signal. The text colour is picked
/// for the best contrast against each shade, in light and dark themes.
class HeatTable extends StatelessWidget {
  const HeatTable({
    required this.rowLabels,
    required this.columnLabels,
    required this.values,
    super.key,
  });

  final List<String> rowLabels;
  final List<String> columnLabels;

  /// One list per row, one figure per column.
  final List<List<int>> values;

  static const double _labelWidth = 180;
  static const double _cellWidth = 56;
  static const List<double> _strength = [0.14, 0.30, 0.46, 0.64, 0.82];

  int get _max {
    var max = 0;
    for (final row in values) {
      for (final value in row) {
        if (value > max) {
          max = value;
        }
      }
    }
    return max;
  }

  /// Shade for step 1 to 5: the primary colour over the surface, stronger as the figure grows.
  static Color shade(ColorScheme scheme, int step) {
    return Color.alphaBlend(scheme.primary.withValues(alpha: _strength[step - 1]), scheme.surface);
  }

  /// Black or white, whichever reads better on [background].
  static Color textOn(Color background) {
    final luminance = background.computeLuminance();
    final againstWhite = 1.05 / (luminance + 0.05);
    final againstBlack = (luminance + 0.05) / 0.05;
    return againstWhite >= againstBlack ? Colors.white : Colors.black;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final max = _max;

    int level(int count) {
      final raw = max == 0 ? 1 : (count * 5 + max - 1) ~/ max;
      return raw < 1 ? 1 : (raw > 5 ? 5 : raw);
    }

    Widget cell(String row, String column, int count) {
      final shaded = count > 0;
      final fill = shaded ? shade(scheme, level(count)) : Colors.transparent;

      return Semantics(
        label: '$row, $column: $count',
        excludeSemantics: true,
        child: Container(
          height: 36,
          margin: const EdgeInsets.all(2),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: fill,
            borderRadius: BorderRadius.circular(8),
            border: shaded ? null : Border.all(color: scheme.outlineVariant),
          ),
          child: Text(
            '$count',
            style: textTheme.labelLarge?.copyWith(
              color: shaded ? textOn(fill) : scheme.onSurfaceVariant,
            ),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Table(
            defaultColumnWidth: const FixedColumnWidth(_cellWidth),
            columnWidths: const {0: FixedColumnWidth(_labelWidth)},
            defaultVerticalAlignment: TableCellVerticalAlignment.middle,
            children: [
              TableRow(
                children: [
                  const SizedBox.shrink(),
                  for (final column in columnLabels)
                    Center(
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text(
                          column,
                          style: textTheme.labelMedium?.copyWith(color: scheme.onSurfaceVariant),
                        ),
                      ),
                    ),
                ],
              ),
              for (var r = 0; r < rowLabels.length; r++)
                TableRow(
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Text(
                        rowLabels[r],
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.bodyMedium,
                      ),
                    ),
                    for (var c = 0; c < columnLabels.length; c++)
                      cell(rowLabels[r], columnLabels[c], values[r][c]),
                  ],
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        ExcludeSemantics(
          child: Row(
            children: [
              Text('Menos', style: textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
              const SizedBox(width: 8),
              for (var step = 1; step <= 5; step++)
                Container(
                  width: 22,
                  height: 14,
                  margin: const EdgeInsets.only(right: 2),
                  decoration: BoxDecoration(
                    color: shade(scheme, step),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              const SizedBox(width: 6),
              Text('Más', style: textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
            ],
          ),
        ),
      ],
    );
  }
}
