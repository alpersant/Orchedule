import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_empty_state.dart';
import '../../../core/widgets/app_list_card.dart';
import '../../../core/widgets/app_status_chip.dart';
import '../domain/season_rules.dart';
import 'rule_number_field.dart';
import 'season_rules_controller.dart';
import 'team_rule_dialog.dart';

/// Edits the scheduling rules of a season: the defaults and the exceptions of single teams.
class SeasonRulesPage extends ConsumerStatefulWidget {
  const SeasonRulesPage({required this.seasonId, super.key});

  final String seasonId;

  @override
  ConsumerState<SeasonRulesPage> createState() => _SeasonRulesPageState();
}

class _SeasonRulesPageState extends ConsumerState<SeasonRulesPage> {
  final _rest = TextEditingController();
  final _week = TextEditingController();

  @override
  void initState() {
    super.initState();
    _rest.addListener(_rebuild);
    _week.addListener(_rebuild);

    final current = ref.read(seasonRulesControllerProvider(widget.seasonId)).overview;
    if (current != null) {
      _apply(current);
    }
  }

  @override
  void dispose() {
    _rest.dispose();
    _week.dispose();
    super.dispose();
  }

  void _rebuild() {
    if (mounted) {
      setState(() {});
    }
  }

  void _apply(RulesOverview overview) {
    _rest.text = '${overview.defaultMinRestHours}';
    _week.text = '${overview.defaultMaxMatchesPerWeek}';
  }

  bool _dirty(RulesOverview overview) =>
      int.tryParse(_rest.text.trim()) != overview.defaultMinRestHours ||
      int.tryParse(_week.text.trim()) != overview.defaultMaxMatchesPerWeek;

  bool get _valid =>
      validateRestHours(_rest.text) == null && validateMatchesPerWeek(_week.text) == null;

  SeasonRulesController get _controller =>
      ref.read(seasonRulesControllerProvider(widget.seasonId).notifier);

  void _message(String text, {SnackBarAction? action}) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text), action: action));
  }

  Future<void> _saveDefaults() async {
    final saved = await _controller.saveDefaults(
      restHours: int.parse(_rest.text.trim()),
      matchesPerWeek: int.parse(_week.text.trim()),
    );

    if (!mounted || !saved) {
      return;
    }

    _message(
      'Reglas guardadas.',
      action: SnackBarAction(
        label: 'Ver auditoría',
        onPressed: () => context.go(
          Uri(path: '/audit', queryParameters: {'seasonId': widget.seasonId}).toString(),
        ),
      ),
    );
  }

  Future<void> _editTeam(TeamRuleEntry team) async {
    final values = await showDialog<TeamRuleValues>(
      context: context,
      builder: (_) => TeamRuleDialog(team: team),
    );

    if (!mounted || values == null) {
      return;
    }

    final saved = await _controller.saveTeamRule(
      team.teamId,
      restHours: values.restHours,
      matchesPerWeek: values.matchesPerWeek,
    );

    if (mounted && saved) {
      _message('Excepción guardada para "${team.teamName}".');
    }
  }

  Future<void> _removeTeam(TeamRuleEntry team) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Quitar excepción'),
        content: Text(
          '"${team.teamName}" volverá a usar las reglas de la temporada.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Quitar excepción'),
          ),
        ],
      ),
    );

    if (!mounted || confirmed != true) {
      return;
    }

    final removed = await _controller.removeTeamRule(team.teamId);

    if (mounted && removed) {
      _message('"${team.teamName}" usa de nuevo las reglas de la temporada.');
    }
  }

  void _back() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/seasons');
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = seasonRulesControllerProvider(widget.seasonId);

    ref.listen<SeasonRulesState>(provider, (previous, next) {
      final overview = next.overview;
      final before = previous?.overview;

      if (overview != null &&
          (before == null ||
              before.defaultMinRestHours != overview.defaultMinRestHours ||
              before.defaultMaxMatchesPerWeek != overview.defaultMaxMatchesPerWeek)) {
        _apply(overview);
      }
    });

    final state = ref.watch(provider);
    final overview = state.overview;

    Widget body;

    if (state.noCalendar) {
      body = AppEmptyState(
        icon: Icons.event_busy_outlined,
        title: 'Esta temporada aún no tiene calendario',
        message: 'Las reglas se guardan junto al calendario. Créalo primero y vuelve aquí.',
        actionLabel: 'Ir al calendario',
        onAction: () => context.go('/seasons/${widget.seasonId}/schedule'),
        accent: AppAccent.blue,
      );
    } else if (overview == null && state.loading) {
      body = const Center(child: CircularProgressIndicator(semanticsLabel: 'Cargando reglas'));
    } else if (overview == null) {
      body = AppEmptyState(
        icon: Icons.cloud_off_outlined,
        title: 'No se han podido cargar las reglas',
        message: state.error ?? 'Inténtalo de nuevo.',
        actionLabel: 'Reintentar',
        onAction: _controller.load,
        accent: AppAccent.orange,
      );
    } else {
      body = _buildContent(context, state, overview);
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Reglas de la temporada'),
        leading: BackButton(onPressed: _back),
        actions: [
          IconButton(
            tooltip: 'Actualizar',
            onPressed: state.loading || state.saving ? null : _controller.load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Column(
        children: [
          if (state.loading || state.saving) const LinearProgressIndicator(minHeight: 3),
          Expanded(child: body),
        ],
      ),
    );
  }

  Widget _buildContent(BuildContext context, SeasonRulesState state, RulesOverview overview) {
    final busy = state.loading || state.saving;
    final canEdit = overview.canManage && !busy;
    final dirty = _dirty(overview);

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 900),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const _HelpCard(),
            if (state.error != null) _ErrorCard(message: state.error!),
            if (!overview.canManage)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text('Solo el organizador puede cambiar las reglas.'),
              ),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Semantics(
                            header: true,
                            child: Text(
                              'Valores para toda la temporada',
                              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                            ),
                          ),
                        ),
                        if (dirty)
                          const AppStatusChip(
                            label: 'Sin guardar',
                            icon: Icons.edit_note,
                            tone: AppTone.warning,
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    RuleNumberField(
                      controller: _rest,
                      enabled: canEdit,
                      label: 'Descanso mínimo entre partidos',
                      unit: 'horas',
                      helper: 'Tiempo que debe pasar entre el final de un partido y el '
                          'inicio del siguiente del mismo equipo. De 0 a $kMaxRestHours horas.',
                      validator: validateRestHours,
                      presets: const [24, 48, 72],
                    ),
                    const SizedBox(height: 16),
                    RuleNumberField(
                      controller: _week,
                      enabled: canEdit,
                      label: 'Máximo de partidos por semana',
                      unit: 'partidos',
                      helper: 'Partidos que puede jugar un mismo equipo en una semana. '
                          'De 1 a $kMaxMatchesPerWeek.',
                      validator: validateMatchesPerWeek,
                      presets: const [1, 2, 3],
                    ),
                    if (overview.canManage) ...[
                      const SizedBox(height: 16),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          FilledButton.icon(
                            onPressed: canEdit && dirty && _valid ? _saveDefaults : null,
                            icon: const Icon(Icons.save_outlined),
                            label: const Text('Guardar reglas'),
                          ),
                          if (dirty)
                            TextButton(
                              onPressed: busy ? null : () => _apply(overview),
                              child: const Text('Descartar cambios'),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            Semantics(
              header: true,
              child: Text(
                'Excepciones por equipo',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              overview.teams.isEmpty
                  ? 'Todavía no hay equipos en el calendario.'
                  : '${overview.exceptions} de ${overview.teams.length} equipos tienen '
                      'una excepción. Pulsa un equipo para crearla o cambiarla.',
            ),
            const SizedBox(height: 12),
            for (final team in overview.teams)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _teamCard(team, overview.canManage, busy),
              ),
          ],
        ),
      ),
    );
  }

  Widget _teamCard(TeamRuleEntry team, bool canManage, bool busy) {
    return AppListCard(
      accent: AppAccent.teal,
      icon: team.overridden ? Icons.tune : Icons.groups,
      title: team.teamName,
      subtitle: describeRule(team.minRestHours, team.maxMatchesPerWeek),
      chips: [
        if (team.overridden)
          const AppStatusChip(label: 'Excepción', icon: Icons.tune, tone: AppTone.info)
        else
          const AppStatusChip(label: 'Usa los valores de la temporada', icon: Icons.link),
      ],
      onTap: canManage && !busy ? () => _editTeam(team) : null,
      trailing: canManage
          ? PopupMenuButton<String>(
              enabled: !busy,
              tooltip: 'Acciones de ${team.teamName}',
              onSelected: (action) {
                if (action == 'edit') {
                  _editTeam(team);
                } else if (action == 'remove') {
                  _removeTeam(team);
                }
              },
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: 'edit',
                  child: Row(
                    children: [
                      const Icon(Icons.edit_outlined),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(team.overridden ? 'Editar excepción' : 'Crear excepción'),
                      ),
                    ],
                  ),
                ),
                if (team.overridden)
                  const PopupMenuItem(
                    value: 'remove',
                    child: Row(
                      children: [
                        Icon(Icons.undo),
                        SizedBox(width: 8),
                        Flexible(child: Text('Quitar excepción')),
                      ],
                    ),
                  ),
              ],
            )
          : null,
    );
  }
}

class _HelpCard extends StatelessWidget {
  const _HelpCard();

  @override
  Widget build(BuildContext context) {
    final pair = AppColors.of(context).info;

    return Card(
      color: pair.container,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.info_outline, color: pair.onContainer),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Estas reglas se aplican cuando cambias un partido a mano: no se admite '
                'una franja que las incumpla. Un calendario generado tiene un partido por '
                'equipo y semana. La auditoría informa de todos los casos que no las cumplan; '
                'los partidos ya confirmados no se mueven.',
                style: TextStyle(color: pair.onContainer),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Semantics(
      liveRegion: true,
      child: Card(
        color: scheme.errorContainer,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Icon(Icons.error_outline, color: scheme.onErrorContainer),
              const SizedBox(width: 12),
              Expanded(
                child: Text(message, style: TextStyle(color: scheme.onErrorContainer)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
