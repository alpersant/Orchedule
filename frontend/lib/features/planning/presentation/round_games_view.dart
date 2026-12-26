import 'dart:collection';

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/choice_badge.dart';
import '../domain/planning_view.dart';
import '../domain/schedule_checks.dart';

/// How the games of a round are shown.
enum GamesViewMode { grid, table, list }

/// Builds the detailed card of a game, with its actions. Call [dismiss] before starting an action so the
/// sheet that holds the card closes first.
typedef GameCardBuilder = Widget Function(
  BuildContext context,
  PlanningGame game,
  VoidCallback dismiss,
);

/// The games of one round as a grid (fields by hour), a table, or the detailed cards.
///
/// Tapping a game in the grid or the table opens its detailed card, so every existing action stays available.
class RoundGamesView extends StatefulWidget {
  const RoundGamesView({
    required this.games,
    required this.cardBuilder,
    required this.emptyMessage,
    super.key,
  });

  final List<PlanningGame> games;
  final GameCardBuilder cardBuilder;
  final String emptyMessage;

  @override
  State<RoundGamesView> createState() => _RoundGamesViewState();
}

class _RoundGamesViewState extends State<RoundGamesView> {
  GamesViewMode? mode;

  void _open(PlanningGame game) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      constraints: const BoxConstraints(maxWidth: 720),
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          child: widget.cardBuilder(
            sheetContext,
            game,
            () => Navigator.of(sheetContext).pop(),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final games = widget.games;
    if (games.isEmpty) {
      return Text(widget.emptyMessage);
    }

    final wide = MediaQuery.sizeOf(context).width >= 700;
    final current = mode ?? (wide ? GamesViewMode.grid : GamesViewMode.list);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ChecksBanner(checks: ScheduleChecks.of(games)),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerLeft,
          child: SegmentedButton<GamesViewMode>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(
                value: GamesViewMode.grid,
                icon: const Icon(Icons.grid_view),
                label: wide ? const Text('Parrilla') : null,
                tooltip: 'Parrilla por campo y hora',
              ),
              ButtonSegment(
                value: GamesViewMode.table,
                icon: const Icon(Icons.table_rows_outlined),
                label: wide ? const Text('Tabla') : null,
                tooltip: 'Tabla de partidos',
              ),
              ButtonSegment(
                value: GamesViewMode.list,
                icon: const Icon(Icons.view_agenda_outlined),
                label: wide ? const Text('Detalle') : null,
                tooltip: 'Tarjetas con detalle',
              ),
            ],
            selected: {current},
            onSelectionChanged: (selection) => setState(() => mode = selection.first),
          ),
        ),
        const SizedBox(height: 16),
        switch (current) {
          GamesViewMode.grid => _GridView(games: games, onOpen: _open),
          GamesViewMode.table => _TableView(games: games, onOpen: _open),
          GamesViewMode.list => Column(
              children: [
                for (final game in games)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: widget.cardBuilder(context, game, () {}),
                  ),
              ],
            ),
        },
      ],
    );
  }
}

class _ChecksBanner extends StatelessWidget {
  const _ChecksBanner({required this.checks});

  final ScheduleChecks checks;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final pair = checks.clean ? colors.success : colors.warning;

    final summary = '${checks.scheduled} con horario · ${checks.pending} pendientes · '
        '${checks.outside} fuera de preferencias · ${checks.confirmed} confirmados';

    return Semantics(
      container: true,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: pair.container,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(checks.clean ? Icons.check_circle_outline : Icons.warning_amber, color: pair.onContainer),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    checks.clean ? 'Sin solapamientos' : 'Hay solapamientos',
                    style: textTheme.titleSmall?.copyWith(color: pair.onContainer, fontWeight: FontWeight.w700),
                  ),
                  if (checks.clean)
                    Text(
                      'Ningún campo ni equipo está ocupado dos veces a la vez en esta jornada.',
                      style: textTheme.bodySmall?.copyWith(color: pair.onContainer),
                    )
                  else
                    for (final problem in checks.problems.take(3))
                      Text(problem, style: textTheme.bodySmall?.copyWith(color: pair.onContainer)),
                  const SizedBox(height: 4),
                  Text(summary, style: textTheme.bodySmall?.copyWith(color: pair.onContainer)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String _status(PlanningGame game) {
  if (game.confirmed) {
    return 'Confirmado';
  }
  if (game.deferred) {
    return 'Pendiente por decisión';
  }
  if (game.localStart == null) {
    return 'Sin horario';
  }
  if (game.fieldId == null) {
    return 'Provisional · campo pendiente';
  }
  return 'Asignado · pendiente de confirmar';
}

String _when(PlanningGame game) {
  final start = game.localStart;
  return start == null ? '—' : '${planningDay(start)} ${planningDate(start)} · ${planningHour(start)}';
}

/// Badge of how a slot fits one team's preferences.
class _FitBadge extends StatelessWidget {
  const _FitBadge(this.fit);

  final String? fit;

  @override
  Widget build(BuildContext context) {
    switch (fit) {
      case 'FIRST':
        return const ChoiceBadge(choice: Choice.first, compact: true);
      case 'SECOND':
        return const ChoiceBadge(choice: Choice.second, compact: true);
      case 'OUTSIDE':
        final scheme = Theme.of(context).colorScheme;
        return Semantics(
          label: 'Fuera de sus preferencias',
          excludeSemantics: true,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: scheme.outline),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.info_outline, size: 12, color: scheme.onSurfaceVariant),
                const SizedBox(width: 4),
                Text(
                  'Fuera',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                ),
              ],
            ),
          ),
        );
      default:
        return const SizedBox.shrink();
    }
  }
}

class _GridView extends StatelessWidget {
  const _GridView({required this.games, required this.onOpen});

  final List<PlanningGame> games;
  final ValueChanged<PlanningGame> onOpen;

  @override
  Widget build(BuildContext context) {
    final scheduled = games.where((g) => g.scheduled).toList();
    final unscheduled = games.where((g) => !g.scheduled).toList();

    final byDay = SplayTreeMap<DateTime, List<PlanningGame>>();
    for (final game in scheduled) {
      final start = game.localStart!;
      byDay.putIfAbsent(DateTime(start.year, start.month, start.day), () => []).add(game);
    }

    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final entry in byDay.entries) ...[
          _DayGrid(day: entry.key, games: entry.value, onOpen: onOpen),
          const SizedBox(height: 20),
        ],
        if (unscheduled.isNotEmpty) ...[
          Semantics(
            header: true,
            child: Text('Sin horario o campo (${unscheduled.length})', style: textTheme.titleMedium),
          ),
          const SizedBox(height: 8),
          for (final game in unscheduled)
            Card(
              child: ListTile(
                title: Text('${game.home} — ${game.away}'),
                subtitle: Text(
                  game.localStart == null ? _status(game) : '${_status(game)} · ${_when(game)}',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => onOpen(game),
              ),
            ),
        ],
      ],
    );
  }
}

class _DayGrid extends StatelessWidget {
  const _DayGrid({required this.day, required this.games, required this.onOpen});

  final DateTime day;
  final List<PlanningGame> games;
  final ValueChanged<PlanningGame> onOpen;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;

    final fieldNames = <String, String>{};
    for (final game in games) {
      fieldNames[game.fieldId ?? game.field ?? ''] = game.field ?? '';
    }
    final fields = fieldNames.keys.toList()
      ..sort((a, b) => fieldNames[a]!.compareTo(fieldNames[b]!));
    final times = games.map((g) => g.localStart!).toSet().toList()..sort();

    List<PlanningGame> at(String field, DateTime time) => games
        .where((g) => (g.fieldId ?? g.field ?? '') == field && g.localStart == time)
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text('${planningDay(day)} ${planningDate(day)}', style: textTheme.titleMedium),
        ),
        Text(
          '${times.length} ${times.length == 1 ? 'franja' : 'franjas'} · '
          '${fields.length} ${fields.length == 1 ? 'campo' : 'campos'}',
          style: textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Table(
            defaultColumnWidth: const FixedColumnWidth(220),
            columnWidths: const {0: FixedColumnWidth(64)},
            defaultVerticalAlignment: TableCellVerticalAlignment.top,
            children: [
              TableRow(
                children: [
                  const SizedBox.shrink(),
                  for (final field in fields)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(4, 0, 4, 6),
                      child: Text(
                        fieldNames[field]!,
                        style: textTheme.labelLarge?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                    ),
                ],
              ),
              for (final time in times)
                TableRow(
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 14),
                      child: Text(
                        planningHour(time),
                        style: textTheme.labelLarge?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                    ),
                    for (final field in fields)
                      _Slot(games: at(field, time), onOpen: onOpen),
                  ],
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Slot extends StatelessWidget {
  const _Slot({required this.games, required this.onOpen});

  final List<PlanningGame> games;
  final ValueChanged<PlanningGame> onOpen;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    if (games.isEmpty) {
      return Semantics(
        label: 'Franja libre',
        excludeSemantics: true,
        child: Container(
          height: 76,
          margin: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: scheme.outlineVariant),
          ),
        ),
      );
    }

    return Column(
      children: [
        for (final game in games) _GameTile(game: game, onTap: () => onOpen(game)),
      ],
    );
  }
}

class _GameTile extends StatelessWidget {
  const _GameTile({required this.game, required this.onTap});

  final PlanningGame game;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    final borderColor = game.confirmed
        ? scheme.primary
        : game.outsidePreferences
            ? scheme.outline
            : scheme.outlineVariant;

    final description = '${game.home} contra ${game.away}, ${_when(game)}, ${game.field ?? 'sin campo'}. '
        '${_status(game)}.';

    Widget team(String name, String? fit) => Row(
          children: [
            Expanded(
              child: Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
            const SizedBox(width: 6),
            _FitBadge(fit),
          ],
        );

    return Semantics(
      button: true,
      label: description,
      excludeSemantics: true,
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.all(4),
        child: Material(
          color: scheme.surfaceContainerLow,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: borderColor, width: game.confirmed ? 2 : 1),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 68),
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    team(game.home, game.homeFit),
                    const SizedBox(height: 4),
                    team(game.away, game.awayFit),
                    if (game.confirmed) ...[
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Icon(Icons.check_circle, size: 14, color: scheme.primary),
                          const SizedBox(width: 4),
                          Text('Confirmado', style: textTheme.labelSmall?.copyWith(color: scheme.primary)),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TableView extends StatelessWidget {
  const _TableView({required this.games, required this.onOpen});

  final List<PlanningGame> games;
  final ValueChanged<PlanningGame> onOpen;

  @override
  Widget build(BuildContext context) {
    final sorted = [...games]..sort((a, b) {
        final x = a.localStart;
        final y = b.localStart;
        if (x == null && y == null) {
          return a.home.compareTo(b.home);
        }
        if (x == null) {
          return 1;
        }
        if (y == null) {
          return -1;
        }
        final byTime = x.compareTo(y);
        return byTime != 0 ? byTime : (a.field ?? '').compareTo(b.field ?? '');
      });

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        showCheckboxColumn: false,
        columns: const [
          DataColumn(label: Text('Partido')),
          DataColumn(label: Text('Horario')),
          DataColumn(label: Text('Campo')),
          DataColumn(label: Text('Local')),
          DataColumn(label: Text('Visitante')),
          DataColumn(label: Text('Estado')),
        ],
        rows: [
          for (final game in sorted)
            DataRow(
              onSelectChanged: (_) => onOpen(game),
              cells: [
                DataCell(Text('${game.home} — ${game.away}')),
                DataCell(Text(_when(game))),
                DataCell(Text(game.field ?? '—')),
                DataCell(_FitBadge(game.homeFit)),
                DataCell(_FitBadge(game.awayFit)),
                DataCell(Text(_status(game))),
              ],
            ),
        ],
      ),
    );
  }
}
