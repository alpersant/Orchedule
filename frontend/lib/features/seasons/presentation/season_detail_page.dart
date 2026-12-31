import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/layout/selected_season.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_empty_state.dart';
import '../../../core/widgets/app_status_chip.dart';
import '../../../core/widgets/metric_card.dart';
import '../../planning/data/planning_api.dart';
import '../../planning/domain/planning_view.dart';
import '../domain/season.dart';
import '../domain/season_format.dart';
import '../domain/season_rounds.dart';
import 'season_form_dialog.dart';
import 'seasons_controller.dart';

final seasonPlanProvider = FutureProvider.autoDispose.family<PlanningView, String>((ref, seasonId) {
  return ref.watch(planningApiProvider).view(seasonId);
});

const double _contentWidth = 1000;

(String, IconData, AppTone) _statusOf(SeasonStatus status) => switch (status) {
      SeasonStatus.draft => ('Borrador', Icons.edit_note, AppTone.info),
      SeasonStatus.active => ('Activa', Icons.check_circle_outline, AppTone.success),
      SeasonStatus.closed => ('Cerrada', Icons.lock_outline, AppTone.neutral),
    };

(String, IconData, AppTone) _roundStatusOf(PlanningRound round) => switch (round.status) {
      'CONFIRMED' => (round.label, Icons.check_circle_outline, AppTone.success),
      'DRAFT' => (round.label, round.partial ? Icons.warning_amber : Icons.edit_note, round.partial ? AppTone.warning : AppTone.info),
      'CANCELLED' => (round.label, Icons.block, AppTone.neutral),
      _ => (round.label, Icons.hourglass_empty, AppTone.neutral),
    };

/// A season opened to look at it: where it stands, its games by round, and its teams. Editing is one action away.
class SeasonDetailPage extends ConsumerWidget {
  const SeasonDetailPage({required this.seasonId, this.clock, super.key});

  final String seasonId;

  /// Source of "today"; tests pass a fixed date.
  final DateTime Function()? clock;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plan = ref.watch(seasonPlanProvider(seasonId));
    final choices = ref.watch(seasonChoicesProvider).valueOrNull ?? const <Season>[];
    final season = choices.where((s) => s.id == seasonId).firstOrNull;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Temporada'),
        leading: IconButton(
          tooltip: 'Volver a temporadas',
          onPressed: () => context.go('/seasons'),
          icon: const Icon(Icons.arrow_back),
        ),
        actions: [
          IconButton(
            tooltip: 'Actualizar',
            onPressed: () => ref.invalidate(seasonPlanProvider(seasonId)),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: plan.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => AppEmptyState(
          icon: Icons.cloud_off_outlined,
          title: 'No se ha podido cargar la temporada',
          message: PlanningApi.message(error),
          actionLabel: 'Reintentar',
          onAction: () => ref.invalidate(seasonPlanProvider(seasonId)),
          accent: AppAccent.orange,
        ),
        data: (data) => _Detail(
          plan: data,
          season: season,
          now: (clock ?? DateTime.now)(),
        ),
      ),
    );
  }
}

class _Detail extends StatelessWidget {
  const _Detail({required this.plan, required this.season, required this.now});

  final PlanningView plan;
  final Season? season;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Column(
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: _contentWidth),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: _Header(plan: plan, season: season),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: _contentWidth),
              child: const TabBar(
                tabs: [
                  Tab(text: 'Resumen'),
                  Tab(text: 'Partidos'),
                  Tab(text: 'Equipos'),
                ],
              ),
            ),
          ),
          Expanded(
            child: TabBarView(
              children: [
                _TabScroll(child: _SummaryTab(plan: plan, now: now)),
                _TabScroll(child: _GamesTab(plan: plan, now: now)),
                _TabScroll(child: _TeamsTab(plan: plan)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TabScroll extends StatelessWidget {
  const _TabScroll({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _contentWidth),
          child: child,
        ),
      ),
    );
  }
}

class _Header extends ConsumerWidget {
  const _Header({required this.plan, required this.season});

  final PlanningView plan;
  final Season? season;

  Future<void> _edit(BuildContext context, WidgetRef ref, Season season) async {
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => SeasonFormDialog(
        repository: ref.read(seasonsRepositoryProvider),
        season: season,
        competition: null,
        competitionName: null,
        onSave: (input) => ref.read(seasonsProvider.notifier).save(input, id: season.id),
      ),
    );

    if (saved == true) {
      ref.invalidate(seasonChoicesProvider);
      ref.invalidate(seasonPlanProvider(season.id));
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Temporada guardada.')));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final start = planningDateOnly(plan.start);
    final end = planningDateOnly(plan.end);
    final current = season;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(header: true, child: Text(plan.name, style: textTheme.headlineSmall)),
        const SizedBox(height: 2),
        Text(
          '${seasonRange(start, end)} · ${seasonWeeks(start, end)} sem.',
          style: textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            if (current != null)
              Builder(builder: (_) {
                final (label, icon, tone) = _statusOf(current.status);
                return AppStatusChip(label: label, icon: icon, tone: tone);
              }),
            if (!plan.configured)
              const AppStatusChip(label: 'Sin calendario', icon: Icons.event_busy_outlined, tone: AppTone.warning),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 12,
          runSpacing: 8,
          children: [
            FilledButton.icon(
              onPressed: () => context.pushNamed('season-schedule', pathParameters: {'seasonId': plan.seasonId}),
              icon: const Icon(Icons.event_note_outlined),
              label: Text(plan.configured ? 'Abrir calendario' : 'Crear calendario'),
            ),
            OutlinedButton.icon(
              onPressed: () => context.go(
                Uri(path: '/audit', queryParameters: {'seasonId': plan.seasonId}).toString(),
              ),
              icon: const Icon(Icons.fact_check_outlined),
              label: const Text('Auditoría'),
            ),
            PopupMenuButton<String>(
              tooltip: 'Más acciones',
              onSelected: (action) {
                switch (action) {
                  case 'edit':
                    if (current != null) {
                      _edit(context, ref, current);
                    }
                    break;
                  case 'availability':
                    context.push('/seasons/${plan.seasonId}/availability');
                    break;
                  case 'rules':
                    context.push('/seasons/${plan.seasonId}/rules');
                    break;
                  case 'readiness':
                    context.push('/seasons/${plan.seasonId}/readiness');
                    break;
                }
              },
              itemBuilder: (_) => [
                if (current != null) const PopupMenuItem(value: 'edit', child: Text('Editar temporada')),
                const PopupMenuItem(value: 'availability', child: Text('Disponibilidad semanal')),
                const PopupMenuItem(value: 'rules', child: Text('Reglas de la temporada')),
                if (current?.status == SeasonStatus.active)
                  const PopupMenuItem(value: 'readiness', child: Text('Preparar jornada')),
              ],
              child: Container(
                height: 48,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: scheme.outline),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('Más', style: textTheme.labelLarge),
                    const SizedBox(width: 4),
                    const Icon(Icons.arrow_drop_down),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _SummaryTab extends StatelessWidget {
  const _SummaryTab({required this.plan, required this.now});

  final PlanningView plan;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    if (!plan.configured) {
      return AppEmptyState(
        icon: Icons.event_note_outlined,
        title: 'Aún no hay calendario',
        message: 'Elige el formato y los equipos para crear los enfrentamientos de la temporada.',
        actionLabel: 'Crear calendario',
        onAction: () => context.pushNamed('season-schedule', pathParameters: {'seasonId': plan.seasonId}),
        accent: AppAccent.blue,
      );
    }

    final round = pickCurrentRound(plan, now);
    final confirmed = plan.rounds.where((r) => r.status == 'CONFIRMED').length;
    final scheduled = plan.games.where((g) => g.scheduled).length;
    final outside = plan.games.where((g) => g.outsidePreferences).length;

    final metrics = [
      MetricCard(icon: Icons.groups_outlined, value: '${plan.participants.length}', label: 'equipos'),
      MetricCard(icon: Icons.verified_outlined, value: '$confirmed de ${plan.rounds.length}', label: 'jornadas publicadas'),
      MetricCard(icon: Icons.event_available_outlined, value: '$scheduled de ${plan.games.length}', label: 'partidos con horario'),
      MetricCard(icon: Icons.info_outline, value: '$outside', label: 'fuera de preferencias'),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            const spacing = 12.0;
            final columns = constraints.maxWidth >= 760 ? 4 : 2;
            final width = (constraints.maxWidth - spacing * (columns - 1)) / columns;

            return Wrap(
              spacing: spacing,
              runSpacing: spacing,
              children: [for (final metric in metrics) SizedBox(width: width, child: metric)],
            );
          },
        ),
        const SizedBox(height: 16),
        if (round != null) _NextRound(plan: plan, round: round),
        const SizedBox(height: 16),
        _Shortcuts(seasonId: plan.seasonId),
      ],
    );
  }
}

class _NextRound extends StatelessWidget {
  const _NextRound({required this.plan, required this.round});

  final PlanningView plan;
  final PlanningRound round;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final span = roundSpan(plan, round);
    final games = plan.games.where((g) => g.round == round.number).toList();
    final days = groupGamesByDay(games);
    final shown = days.expand((d) => d.games).take(5).toList();
    final (label, icon, tone) = _roundStatusOf(round);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text('Jornada ${round.number}', style: textTheme.titleLarge),
                  ),
                ),
                AppStatusChip(label: label, icon: icon, tone: tone),
              ],
            ),
            Text(
              'Semana ${round.week} · ${planningDate(span.start)} — ${planningDate(span.end)}',
              style: textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 12),
            if (games.isEmpty)
              const Text('Esta jornada aún no tiene partidos.')
            else ...[
              for (final game in shown) _GameRow(game: game),
              if (games.length > shown.length)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    'y ${games.length - shown.length} más',
                    style: textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                ),
            ],
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => DefaultTabController.of(context).animateTo(1),
                icon: const Icon(Icons.sports_soccer_outlined),
                label: const Text('Ver todos los partidos'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Shortcuts extends StatelessWidget {
  const _Shortcuts({required this.seasonId});

  final String seasonId;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    Widget tile(IconData icon, String title, String detail, VoidCallback onTap) => ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(icon),
          title: Text(title),
          subtitle: Text(detail),
          trailing: const Icon(Icons.chevron_right),
          onTap: onTap,
        );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(header: true, child: Text('Accesos directos', style: textTheme.titleLarge)),
            const SizedBox(height: 4),
            tile(
              Icons.stadium_outlined,
              'Disponibilidad semanal',
              'Qué campos se pueden usar cada semana.',
              () => context.push('/seasons/$seasonId/availability'),
            ),
            tile(
              Icons.rule_folder_outlined,
              'Reglas de la temporada',
              'Descansos y límites que debe respetar el calendario.',
              () => context.push('/seasons/$seasonId/rules'),
            ),
            tile(
              Icons.leaderboard_outlined,
              'Clasificación',
              'Puntos, diferencias y criterios de desempate.',
              () => context.push('/seasons/$seasonId/standings'),
            ),
            tile(
              Icons.fact_check_outlined,
              'Auditoría de equidad',
              'Comprueba que cada equipo ha sido tratado con justicia.',
              () => context.go(Uri(path: '/audit', queryParameters: {'seasonId': seasonId}).toString()),
            ),
          ],
        ),
      ),
    );
  }
}

class _GamesTab extends StatefulWidget {
  const _GamesTab({required this.plan, required this.now});

  final PlanningView plan;
  final DateTime now;

  @override
  State<_GamesTab> createState() => _GamesTabState();
}

class _GamesTabState extends State<_GamesTab> {
  int? round;
  String query = '';

  @override
  void initState() {
    super.initState();
    round = pickCurrentRound(widget.plan, widget.now)?.number;
  }

  List<PlanningRound> get _rounds => [...widget.plan.rounds]..sort((a, b) => a.number.compareTo(b.number));

  void _step(int delta) {
    final numbers = _rounds.map((r) => r.number).toList();
    final index = numbers.indexOf(round ?? -1) + delta;
    if (index >= 0 && index < numbers.length) {
      setState(() => round = numbers[index]);
    }
  }

  bool _matches(PlanningGame game) {
    final text = query.trim().toLowerCase();
    if (text.isEmpty) {
      return true;
    }
    return [game.home, game.away, game.field ?? '', game.venue ?? ''].any((v) => v.toLowerCase().contains(text));
  }

  @override
  Widget build(BuildContext context) {
    final plan = widget.plan;
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;

    if (plan.rounds.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Text('Todavía no hay jornadas. Crea el calendario para ver los partidos.'),
      );
    }

    final current = _rounds.firstWhere((r) => r.number == round, orElse: () => _rounds.first);
    final span = roundSpan(plan, current);
    final games = plan.games.where((g) => g.round == current.number && _matches(g)).toList();
    final groups = groupGamesByDay(games);
    final numbers = _rounds.map((r) => r.number).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconButton(
              tooltip: 'Jornada anterior',
              onPressed: numbers.indexOf(current.number) > 0 ? () => _step(-1) : null,
              icon: const Icon(Icons.chevron_left),
            ),
            Expanded(
              child: DropdownButtonFormField<int>(
                value: current.number,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Jornada'),
                items: [
                  for (final r in _rounds)
                    DropdownMenuItem(value: r.number, child: Text('Jornada ${r.number} · ${r.label}')),
                ],
                onChanged: (value) => setState(() => round = value),
              ),
            ),
            IconButton(
              tooltip: 'Jornada siguiente',
              onPressed: numbers.indexOf(current.number) < numbers.length - 1 ? () => _step(1) : null,
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          'Semana ${current.week} · ${planningDate(span.start)} — ${planningDate(span.end)}',
          style: textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
        ),
        const SizedBox(height: 12),
        TextField(
          onChanged: (value) => setState(() => query = value),
          decoration: const InputDecoration(
            hintText: 'Buscar equipo o campo',
            prefixIcon: Icon(Icons.search),
          ),
        ),
        const SizedBox(height: 16),
        if (groups.isEmpty)
          Text(query.trim().isEmpty ? 'Esta jornada aún no tiene partidos.' : 'Ningún partido coincide con la búsqueda.')
        else
          for (final group in groups) ...[
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Semantics(
                header: true,
                child: Text(
                  group.day == null ? 'Sin horario' : '${planningDay(group.day!)} ${planningDate(group.day!)}',
                  style: textTheme.titleMedium,
                ),
              ),
            ),
            for (final game in group.games) _GameRow(game: game),
            const SizedBox(height: 12),
          ],
      ],
    );
  }
}

class _GameRow extends StatelessWidget {
  const _GameRow({required this.game});

  final PlanningGame game;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final start = game.localStart;
    final place = [game.field, game.venue].whereType<String>().join(' · ');

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 56,
              child: Text(
                start == null ? '—' : planningHour(start),
                style: textTheme.titleMedium,
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${game.home} vs ${game.away}', style: textTheme.titleSmall),
                  if (place.isNotEmpty)
                    Text(place, style: textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
                  if (!game.scheduled || game.outsidePreferences || game.confirmed)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          if (!game.scheduled)
                            const AppStatusChip(label: 'Sin horario', icon: Icons.schedule, tone: AppTone.warning),
                          if (game.outsidePreferences)
                            const AppStatusChip(label: 'Fuera de preferencias', icon: Icons.info_outline),
                          if (game.confirmed)
                            const AppStatusChip(
                              label: 'Publicado',
                              icon: Icons.check_circle_outline,
                              tone: AppTone.success,
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TeamsTab extends StatelessWidget {
  const _TeamsTab({required this.plan});

  final PlanningView plan;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final lines = teamLines(plan);

    if (lines.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Text('Los equipos aparecerán cuando se cree el calendario.'),
      );
    }

    return Column(
      children: [
        for (final line in lines)
          Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              title: Text(line.name),
              subtitle: Text(
                line.firstPercent == null
                    ? '${line.games} ${line.games == 1 ? 'partido' : 'partidos'}'
                    : '${line.games} ${line.games == 1 ? 'partido' : 'partidos'} · '
                        '${line.firstPercent} % en su primera opción',
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
              trailing: IconButton(
                tooltip: 'Preferencias de ${line.name}',
                icon: const Icon(Icons.tune),
                onPressed: () => context.go(
                  '/teams/${line.id}/preferences?name=${Uri.encodeQueryComponent(line.name)}',
                ),
              ),
            ),
          ),
      ],
    );
  }
}
