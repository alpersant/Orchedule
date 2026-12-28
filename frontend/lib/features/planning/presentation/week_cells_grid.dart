import 'package:flutter/material.dart';

import '../domain/field_week_cells.dart';
import 'opening_grid.dart' show kWeekDays;
import 'spanish_weekdays.dart';

const Map<String, String> _shortDays = {
  'MONDAY': 'Lun',
  'TUESDAY': 'Mar',
  'WEDNESDAY': 'Mié',
  'THURSDAY': 'Jue',
  'FRIDAY': 'Vie',
  'SATURDAY': 'Sáb',
  'SUNDAY': 'Dom',
};

typedef DayToggle = void Function(String day, List<String> hours);
typedef HourToggle = void Function(String hour, List<String> days);

/// Grid of the cells a field offers in one week: one row per start hour, one column per day.
///
/// Colour is never the only signal. Every state has its own icon and a spoken label:
/// a check opens as usual, a plus is open only this week, a cross is closed only this week and a dash is closed.
/// When [editing] is true a cell, a whole day or a whole hour can be toggled; otherwise the grid only shows.
class WeekCellsGrid extends StatelessWidget {
  const WeekCellsGrid({
    required this.cells,
    required this.open,
    required this.fieldEnabled,
    this.editing = false,
    this.onToggleCell,
    this.onToggleDay,
    this.onToggleHour,
    super.key,
  });

  final FieldWeekCells cells;

  /// Cells that are open now, which may differ from [FieldWeekCells.openCells] while editing.
  final Set<String> open;

  /// Whether the field is available this week. When it is not, open cells are drawn muted.
  final bool fieldEnabled;

  final bool editing;
  final ValueChanged<String>? onToggleCell;
  final DayToggle? onToggleDay;
  final HourToggle? onToggleHour;

  static const double _labelWidth = 52;

  /// Start hours shown as rows. While editing the grid always covers 09:00 to 22:00.
  static List<int> rowsFor(FieldWeekCells cells, Set<String> open, {required bool editing}) {
    final used = <int>{};
    for (final hour in cells.baseHours) {
      final number = hourNumber(hour);
      if (number != null) {
        used.add(number);
      }
    }
    for (final key in open) {
      final number = hourNumber(hourOfKey(key));
      if (number != null) {
        used.add(number);
      }
    }
    if (editing) {
      used
        ..add(kFirstHour)
        ..add(kLastHour);
    }
    if (used.isEmpty) {
      return const [];
    }
    final sorted = used.toList()..sort();
    return [for (var hour = sorted.first; hour <= sorted.last; hour++) hour];
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final rows = rowsFor(cells, open, editing: editing);

    if (rows.isEmpty) {
      return Text(
        'Este campo no tiene horas de apertura.',
        style: textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
      );
    }

    final labels = [for (final hour in rows) hourLabel(hour)];
    final headerStyle = textTheme.labelMedium?.copyWith(color: scheme.onSurfaceVariant);

    return Column(
      children: [
        Row(
          children: [
            const SizedBox(width: _labelWidth),
            for (final day in kWeekDays)
              Expanded(
                child: _Header(
                  label: _shortDays[day]!,
                  style: headerStyle,
                  tooltip: 'Abrir o cerrar todo el día: ${weekdayEs(day)}',
                  onTap: editing && onToggleDay != null ? () => onToggleDay!(day, labels) : null,
                  centered: true,
                ),
              ),
          ],
        ),
        const SizedBox(height: 4),
        for (final label in labels)
          Row(
            children: [
              SizedBox(
                width: _labelWidth,
                child: _Header(
                  label: label,
                  style: headerStyle,
                  tooltip: 'Abrir o cerrar las $label en todos los días',
                  onTap: editing && onToggleHour != null ? () => onToggleHour!(label, kWeekDays) : null,
                  centered: false,
                ),
              ),
              for (final day in kWeekDays)
                Expanded(
                  child: _CellView(
                    key: ValueKey('cell-${cellKey(day, label)}'),
                    state: weekCellState(cells, open, day, label),
                    fieldEnabled: fieldEnabled,
                    description: '${weekdayEs(day)} $label',
                    onTap: editing && onToggleCell != null ? () => onToggleCell!(cellKey(day, label)) : null,
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

/// What each icon of the grid means.
class WeekCellsLegend extends StatelessWidget {
  const WeekCellsLegend({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    Widget item(IconData icon, String text) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: scheme.onSurfaceVariant),
            const SizedBox(width: 4),
            Text(text, style: textTheme.bodySmall),
          ],
        );

    return Wrap(
      spacing: 16,
      runSpacing: 4,
      children: [
        item(Icons.check, 'Abre'),
        item(Icons.add, 'Abierto solo esta semana'),
        item(Icons.close, 'Cerrado solo esta semana'),
        item(Icons.remove, 'Cerrado'),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.label,
    required this.style,
    required this.tooltip,
    required this.onTap,
    required this.centered,
  });

  final String label;
  final TextStyle? style;
  final String tooltip;
  final VoidCallback? onTap;
  final bool centered;

  @override
  Widget build(BuildContext context) {
    final text = Text(label, style: style);

    if (onTap == null) {
      return centered ? Center(child: text) : text;
    }

    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: centered ? Center(child: text) : text,
        ),
      ),
    );
  }
}

class _CellView extends StatelessWidget {
  const _CellView({
    required this.state,
    required this.fieldEnabled,
    required this.description,
    required this.onTap,
    super.key,
  });

  final WeekCellState state;
  final bool fieldEnabled;
  final String description;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    final (background, foreground, border, icon, spoken) = switch (state) {
      WeekCellState.baseOpen => fieldEnabled
          ? (scheme.primaryContainer, scheme.onPrimaryContainer, Colors.transparent, Icons.check, 'abre')
          : (
              scheme.surfaceContainerHigh,
              scheme.onSurfaceVariant,
              Colors.transparent,
              Icons.check,
              'abre, pero el campo no está habilitado esta semana',
            ),
      WeekCellState.extraOpen => (
          scheme.tertiaryContainer,
          scheme.onTertiaryContainer,
          Colors.transparent,
          Icons.add,
          'abierto solo esta semana',
        ),
      WeekCellState.closedThisWeek => (
          Colors.transparent,
          scheme.error,
          scheme.error,
          Icons.close,
          'cerrado solo esta semana',
        ),
      WeekCellState.closed => (
          Colors.transparent,
          scheme.outline,
          scheme.outlineVariant,
          Icons.remove,
          'cerrado',
        ),
    };

    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(8),
      side: BorderSide(color: border),
    );

    return Semantics(
      label: '$description: $spoken',
      button: onTap != null,
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.all(2),
        child: Material(
          color: background,
          shape: shape,
          child: InkWell(
            onTap: onTap,
            customBorder: shape,
            child: SizedBox(
              height: 36,
              child: Center(child: Icon(icon, size: 16, color: foreground)),
            ),
          ),
        ),
      ),
    );
  }
}
