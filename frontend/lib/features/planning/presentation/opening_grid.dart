import 'package:flutter/material.dart';

import 'spanish_weekdays.dart';

/// Days in the order the week is shown, with the enum names the server uses.
const List<String> kWeekDays = [
  'MONDAY',
  'TUESDAY',
  'WEDNESDAY',
  'THURSDAY',
  'FRIDAY',
  'SATURDAY',
  'SUNDAY',
];

const Map<String, String> _shortDays = {
  'MONDAY': 'Lun',
  'TUESDAY': 'Mar',
  'WEDNESDAY': 'Mié',
  'THURSDAY': 'Jue',
  'FRIDAY': 'Vie',
  'SATURDAY': 'Sáb',
  'SUNDAY': 'Dom',
};

/// Weekly grid of the hours a field is open: one row per start hour, one column per day.
///
/// Colour is never the only signal: open cells carry a check and closed cells a dash, and each cell has a
/// spoken label. The grid is read-only; the general opening is edited from the panel.
class OpeningGrid extends StatelessWidget {
  const OpeningGrid({
    required this.days,
    required this.hours,
    required this.enabled,
    super.key,
  });

  /// Enum names of the open days, for example `MONDAY`.
  final Set<String> days;

  /// Start hours as `HH:mm`.
  final Set<String> hours;

  /// Whether the field is available this week. When it is not, open cells are drawn muted.
  final bool enabled;

  static const double _labelWidth = 52;

  List<int> _rows() {
    final starts = hours
        .map((hour) => int.tryParse(hour.split(':').first))
        .whereType<int>()
        .toList()
      ..sort();

    if (starts.isEmpty) {
      return const [];
    }

    return [for (var hour = starts.first; hour <= starts.last; hour++) hour];
  }

  static String _label(int hour) => '${hour.toString().padLeft(2, '0')}:00';

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final rows = _rows();

    if (rows.isEmpty) {
      return Text(
        'Este campo no tiene horas de apertura.',
        style: textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
      );
    }

    return Column(
      children: [
        Row(
          children: [
            const SizedBox(width: _labelWidth),
            for (final day in kWeekDays)
              Expanded(
                child: Center(
                  child: Text(
                    _shortDays[day]!,
                    style: textTheme.labelMedium?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 4),
        for (final hour in rows)
          Row(
            children: [
              SizedBox(
                width: _labelWidth,
                child: Text(
                  _label(hour),
                  style: textTheme.labelMedium?.copyWith(color: scheme.onSurfaceVariant),
                ),
              ),
              for (final day in kWeekDays)
                Expanded(
                  child: _Cell(
                    open: days.contains(day) && hours.contains(_label(hour)),
                    enabled: enabled,
                    description: '${weekdayEs(day)} ${_label(hour)}',
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

class _Cell extends StatelessWidget {
  const _Cell({
    required this.open,
    required this.enabled,
    required this.description,
  });

  final bool open;
  final bool enabled;
  final String description;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    final (background, foreground, border) = !open
        ? (Colors.transparent, scheme.outline, scheme.outlineVariant)
        : enabled
            ? (scheme.primaryContainer, scheme.onPrimaryContainer, Colors.transparent)
            : (scheme.surfaceContainerHigh, scheme.onSurfaceVariant, Colors.transparent);

    final state = !open
        ? 'cerrado'
        : enabled
            ? 'disponible'
            : 'abierto, pero el campo no está habilitado esta semana';

    return Semantics(
      label: '$description: $state',
      excludeSemantics: true,
      child: Container(
        height: 36,
        margin: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: border),
        ),
        child: Icon(open ? Icons.check : Icons.remove, size: 16, color: foreground),
      ),
    );
  }
}
