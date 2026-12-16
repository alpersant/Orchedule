import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../domain/season.dart';
import 'seasons_controller.dart';
import 'season_form_dialog.dart';
import 'season_delete_dialog.dart';
import 'competition_picker.dart';

class SeasonsPage extends ConsumerStatefulWidget {
  const SeasonsPage({
    this.competitionId,
    this.competitionName,
    this.openCreate = false,
    super.key,
  });

  /// Competition used as the initial filter, usually received from the competitions screen.
  final String? competitionId;
  final String? competitionName;

  /// Opens the creation form as soon as the screen is shown.
  final bool openCreate;

  @override
  ConsumerState<SeasonsPage> createState() => _SeasonsPageState();
}

class _SeasonsPageState extends ConsumerState<SeasonsPage> {
  final _search = TextEditingController();
  bool _dialogOpen = false;
  bool _showHelp = true;

  @override
  void initState() {
    super.initState();
    _applyInitialRequest();
  }

  @override
  void didUpdateWidget(covariant SeasonsPage oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.competitionId != widget.competitionId ||
        oldWidget.openCreate != widget.openCreate) {
      // Navigating back to the plain seasons route must drop a filter inherited from a competition.
      _applyInitialRequest(clearFilterIfNone: oldWidget.competitionId != null);
    }
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  /// Applies the competition filter and the "create" request received through the route.
  void _applyInitialRequest({bool clearFilterIfNone = false}) {
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;

      final controller = ref.read(seasonsProvider.notifier);
      final id = widget.competitionId;

      if (id != null && id.isNotEmpty) {
        controller.competition = CompetitionOption(
          id,
          widget.competitionName ?? 'Competición seleccionada',
        );
        await controller.load(page: 0);
      } else if (clearFilterIfNone) {
        controller.competition = null;
        await controller.load(page: 0);
      }

      if (!mounted) return;

      if (widget.openCreate) {
        await _form();
      }
    });
  }

  void _message(String text) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(text)),
      );
    }
  }

  Future<void> _form({Season? season}) async {
    if (_dialogOpen) return;

    _dialogOpen = true;

    final controller = ref.read(seasonsProvider.notifier);
    final filter = controller.competition;

    try {
      final saved = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (_) => SeasonFormDialog(
          repository: ref.read(seasonsRepositoryProvider),
          season: season,
          competition: season == null ? filter : null,
          competitionName: season != null && filter?.id == season.competitionId
              ? filter?.name
              : null,
          onSave: (input) => controller.save(
            input,
            id: season?.id,
          ),
        ),
      );

      if (saved == true) {
        _message('Temporada guardada.');
      }
    } finally {
      _dialogOpen = false;
    }
  }

  Future<void> _delete(List<Season> seasons) async {
    if (_dialogOpen || seasons.isEmpty) return;

    _dialogOpen = true;

    try {
      final confirmed = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (_) => SeasonDeleteDialog(
          names: seasons.map((s) => s.name).toList(),
        ),
      );

      if (!mounted || confirmed != true) return;

      final controller = ref.read(seasonsProvider.notifier);

      if (seasons.length == 1) {
        final ok = await controller.delete(seasons.single.id);

        if (mounted) {
          _message(
            ok
                ? 'Temporada eliminada.'
                : ref.read(seasonsProvider).error ??
                'No se pudo eliminar.',
          );
        }
      } else {
        final result = await controller.deleteMany(
          seasons.map((s) => s.id).toList(),
        );

        if (!mounted) return;

        if (result == null) {
          _message(
            ref.read(seasonsProvider).error ??
                'No se pudo completar el borrado.',
          );
          return;
        }

        _message(
          '${result.deletedIds.length} eliminadas; '
              '${result.failures.length} incidencias.',
        );

        if (result.failures.isNotEmpty) {
          await showDialog<void>(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Text('Incidencias del borrado'),
              scrollable: true,
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: result.failures.map((failure) {
                  final matches = seasons
                      .where((s) => s.id == failure.seasonId);
                  final name = matches.isEmpty
                      ? failure.seasonId
                      : matches.first.name;

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text('$name: ${failure.reason}'),
                  );
                }).toList(),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Cerrar'),
                ),
              ],
            ),
          );
        }
      }
    } finally {
      _dialogOpen = false;
    }
  }

  Future<void> _transition(Season season, bool activate) async {
    if (_dialogOpen) return;

    _dialogOpen = true;

    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(
            activate ? 'Activar temporada' : 'Cerrar temporada',
          ),
          content: Text(
            '¿Confirmas la operación para "${season.name}"?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Confirmar'),
            ),
          ],
        ),
      );

      if (!mounted || confirmed != true) return;

      final controller = ref.read(seasonsProvider.notifier);
      final ok = activate
          ? await controller.activate(season.id)
          : await controller.close(season.id);

      if (mounted) {
        _message(
          ok
              ? 'Estado actualizado.'
              : ref.read(seasonsProvider).error ??
              'No se pudo actualizar.',
        );
      }
    } finally {
      _dialogOpen = false;
    }
  }

  void _openAvailability(Season season) {
    context.push('/seasons/${season.id}/availability');
  }

  void _openReadiness(Season season) {
    context.push('/seasons/${season.id}/readiness');
  }

  Widget _buildEmptyState(SeasonsState state, bool busy) {
    final controller = ref.read(seasonsProvider.notifier);
    final competition = controller.competition;

    if (state.loading) {
      return const Center(child: Text('Cargando temporadas…'));
    }

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              competition == null
                  ? 'No hay temporadas para estos filtros.'
                  : 'La competición "${competition.name}" todavía no tiene temporadas.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            const Text(
              'Una temporada es una edición con fechas: ahí se configuran los campos '
              'disponibles y se genera el calendario.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: busy ? null : () => _form(),
              icon: const Icon(Icons.add),
              label: Text(
                competition == null
                    ? 'Crear temporada'
                    : 'Crear temporada para ${competition.name}',
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(seasonsProvider);
    final controller = ref.read(seasonsProvider.notifier);
    final busy = state.loading || state.saving;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          state.selected.isEmpty
              ? 'Temporadas'
              : '${state.selected.length} seleccionadas',
        ),
        actions: [
          if (state.selected.isNotEmpty)
            IconButton(
              tooltip: 'Cancelar selección',
              onPressed: busy ? null : () => controller.selectPage(false),
              icon: const Icon(Icons.close),
            ),
          if (state.selected.isNotEmpty)
            IconButton(
              tooltip: 'Eliminar seleccionadas',
              onPressed: busy
                  ? null
                  : () => _delete(
                state.items
                    .where((s) => state.selected.contains(s.id))
                    .toList(),
              ),
              icon: Icon(
                Icons.delete_sweep_outlined,
                color: Theme.of(context).colorScheme.error,
              ),
            ),
          IconButton(
            tooltip: 'Actualizar',
            onPressed: busy ? null : () => controller.load(),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: busy ? null : () => _form(),
        icon: const Icon(Icons.add),
        label: const Text('Nueva temporada'),
      ),
      body: Column(
        children: [
          if (_showHelp)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Card(
                color: Theme.of(context).colorScheme.secondaryContainer,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 4, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Cada temporada pertenece a una competición. Desde aquí se '
                          'configura la disponibilidad semanal de campos, se prepara '
                          'cada jornada y se consulta el calendario de partidos.',
                          style: TextStyle(
                            color: Theme.of(context)
                                .colorScheme
                                .onSecondaryContainer,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Ocultar ayuda',
                        onPressed: () => setState(() => _showHelp = false),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                TextField(
                  controller: _search,
                  maxLength: 150,
                  enabled: !busy,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (value) {
                    controller.search = value;
                    controller.load(page: 0);
                  },
                  decoration: InputDecoration(
                    labelText: 'Buscar temporada',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: IconButton(
                      tooltip: 'Buscar',
                      onPressed: busy
                          ? null
                          : () {
                        controller.search = _search.text;
                        controller.load(page: 0);
                      },
                      icon: const Icon(Icons.arrow_forward),
                    ),
                    border: const OutlineInputBorder(),
                  ),
                ),
                Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    OutlinedButton.icon(
                      icon: const Icon(Icons.emoji_events_outlined),
                      label: Text(
                        controller.competition?.name ??
                            'Todas las competiciones',
                      ),
                      onPressed: busy
                          ? null
                          : () async {
                        final selected =
                        await pickSeasonCompetition(
                          context,
                          ref.read(seasonsRepositoryProvider),
                        );

                        if (!mounted || selected == null) return;

                        controller.competition = selected;
                        controller.load(page: 0);
                      },
                    ),
                    if (controller.competition != null)
                      TextButton(
                        onPressed: busy
                            ? null
                            : () {
                          controller.competition = null;
                          controller.load(page: 0);
                        },
                        child: const Text('Quitar filtro'),
                      ),
                    DropdownButton<SeasonStatus>(
                      value: controller.status,
                      hint: const Text('Todos los estados'),
                      onChanged: busy
                          ? null
                          : (value) {
                        controller.status = value;
                        controller.load(page: 0);
                      },
                      items: SeasonStatus.values
                          .map(
                            (status) => DropdownMenuItem(
                          value: status,
                          child: Text(seasonStatusLabel(status)),
                        ),
                      )
                          .toList(),
                    ),
                    if (controller.status != null)
                      TextButton(
                        onPressed: busy
                            ? null
                            : () {
                          controller.status = null;
                          controller.load(page: 0);
                        },
                        child: const Text('Todos los estados'),
                      ),
                  ],
                ),
              ],
            ),
          ),
          if (state.loading || state.saving) const LinearProgressIndicator(),
          if (state.error != null)
            MaterialBanner(
              content: Text(state.error!),
              actions: [
                TextButton(
                  onPressed: busy ? null : () => controller.load(),
                  child: const Text('Reintentar'),
                ),
              ],
            ),
          if (state.items.isNotEmpty)
            Row(
              children: [
                Checkbox(
                  value: state.selected.length == state.items.length,
                  onChanged: busy
                      ? null
                      : (value) => controller.selectPage(value ?? false),
                ),
                const Text('Seleccionar esta página'),
                const Spacer(),
                Padding(
                  padding: const EdgeInsets.only(right: 16),
                  child: Text('${state.total} temporadas'),
                ),
              ],
            ),
          Expanded(
            child: state.items.isEmpty
                ? _buildEmptyState(state, busy)
                : ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
              itemCount: state.items.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (_, index) {
                final season = state.items[index];

                return Card(
                  child: ListTile(
                    leading: Checkbox(
                      value: state.selected.contains(season.id),
                      onChanged: busy
                          ? null
                          : (_) => controller.toggle(season.id),
                    ),
                    title: Text(season.name),
                    subtitle: Text(
                      '${seasonStatusLabel(season.status)} · '
                          '${dateOnly(season.startDate)} — '
                          '${dateOnly(season.endDate)}'
                          '${season.competitionId == null ? ' · Pendiente de asociar competición' : ''}',
                    ),
                    onTap: busy ? null : () => _form(season: season),
                    trailing: PopupMenuButton<String>(
                      enabled: !busy,
                      tooltip: 'Acciones de temporada',
                      onSelected: (action) {
                        switch (action) {
                          case 'edit':
                            _form(season: season);
                            break;
                          case 'availability':
                            _openAvailability(season);
                            break;
                          case 'schedule':
                            context.pushNamed('season-schedule', pathParameters: {'seasonId': season.id});
                            break;
                          case 'readiness':
                            _openReadiness(season);
                            break;
                          case 'activate':
                            _transition(season, true);
                            break;
                          case 'close':
                            _transition(season, false);
                            break;
                          case 'delete':
                            _delete([season]);
                            break;
                        }
                      },
                      itemBuilder: (_) => [
                        const PopupMenuItem(
                          value: 'edit',
                          child: Text('Editar'),
                        ),
                        const PopupMenuItem(
                          value: 'availability',
                          child: Text('Disponibilidad semanal'),
                        ),
                        if (season.status == SeasonStatus.active)
                          const PopupMenuItem(
                            value: 'readiness',
                            child: Text('Preparar jornada'),
                          ),
                        if (season.status != SeasonStatus.closed &&
                            !(season.status == SeasonStatus.active &&
                                season.active))
                          const PopupMenuItem(
                            value: 'activate',
                            child: Text('Activar'),
                          ),
                        if (season.status != SeasonStatus.closed)
                          const PopupMenuItem(
                            value: 'close',
                            child: Text('Cerrar'),
                          ),
                        const PopupMenuItem(
                          value: 'schedule',
                          child: Text('Calendario de partidos'),
                        ),
                        const PopupMenuDivider(),
                        const PopupMenuItem(
                          value: 'delete',
                          child: Text('Eliminar'),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          SafeArea(
            top: false,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                TextButton(
                  onPressed: !busy && state.page > 0
                      ? () => controller.load(page: state.page - 1)
                      : null,
                  child: const Text('Anterior'),
                ),
                Text(
                  'Página ${state.page + 1} de '
                      '${state.totalPages == 0 ? 1 : state.totalPages}',
                ),
                TextButton(
                  onPressed: !busy && state.page + 1 < state.totalPages
                      ? () => controller.load(page: state.page + 1)
                      : null,
                  child: const Text('Siguiente'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
