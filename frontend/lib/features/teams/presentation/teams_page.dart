import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_list_body.dart';
import '../../../core/widgets/app_list_card.dart';
import '../../../core/widgets/app_pager.dart';
import '../../../core/widgets/app_search_field.dart';
import '../../../core/widgets/app_status_chip.dart';
import '../domain/team.dart';
import 'team_form_page.dart';
import 'teams_controller.dart';

class TeamsPage extends ConsumerStatefulWidget {
  const TeamsPage({super.key});

  @override
  ConsumerState<TeamsPage> createState() => _TeamsPageState();
}

class _TeamsPageState extends ConsumerState<TeamsPage> {
  final Set<String> _selectedIds = <String>{};

  Future<void> _openForm({Team? team}) async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => TeamFormPage(team: team),
      ),
    );
  }

  Future<bool> _confirm({
    required String title,
    required String content,
    required String action,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(title),
          content: Text(content),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop(false);
              },
              child: const Text('Cancelar'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor:
                Theme.of(dialogContext).colorScheme.error,
                foregroundColor:
                Theme.of(dialogContext).colorScheme.onError,
              ),
              onPressed: () {
                Navigator.of(dialogContext).pop(true);
              },
              child: Text(action),
            ),
          ],
        );
      },
    );

    return result ?? false;
  }

  Future<void> _deleteOne(Team team) async {
    final confirmed = await _confirm(
      title: 'Eliminar equipo',
      content: '¿Quieres eliminar definitivamente "${team.name}"?\n\n'
          'Esta acción no se puede deshacer.',
      action: 'Eliminar',
    );

    if (!confirmed || !mounted) {
      return;
    }

    final deleted = await ref
        .read(teamsProvider.notifier)
        .deleteById(team.id);

    if (!mounted) {
      return;
    }

    if (!deleted) {
      _showError();
    }
  }

  Future<void> _deleteSelected() async {
    if (_selectedIds.isEmpty) {
      return;
    }

    final selectedIds = _selectedIds.toList();
    final count = selectedIds.length;

    final confirmed = await _confirm(
      title: 'Eliminar equipos',
      content: '¿Quieres eliminar los $count equipos seleccionados?\n\n'
          'Esta acción no se puede deshacer.',
      action: 'Eliminar $count',
    );

    if (!confirmed || !mounted) {
      return;
    }

    final deleted = await ref
        .read(teamsProvider.notifier)
        .deleteBulk(selectedIds);

    if (!mounted) {
      return;
    }

    if (deleted) {
      setState(() {
        _selectedIds.clear();
      });
    } else {
      _showError();
    }
  }

  void _showError() {
    final error = ref.read(teamsProvider).error;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          error ?? 'No se ha podido completar la operación.',
        ),
      ),
    );
  }

  void _setSelected(String teamId, bool selected) {
    setState(() {
      if (selected) {
        _selectedIds.add(teamId);
      } else {
        _selectedIds.remove(teamId);
      }
    });
  }

  void _search(String text) {
    setState(() => _selectedIds.clear());
    ref.read(teamsProvider.notifier).load(page: 0, search: text);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(teamsProvider);
    final selectionMode = _selectedIds.isNotEmpty;

    return Scaffold(
      appBar: AppBar(
        title: selectionMode
            ? Text('${_selectedIds.length} seleccionados')
            : const Text('Equipos'),
        leading: selectionMode
            ? IconButton(
                tooltip: 'Cancelar selección',
                onPressed: () => setState(_selectedIds.clear),
                icon: const Icon(Icons.close),
              )
            : null,
        actions: [
          if (selectionMode)
            IconButton(
              tooltip: 'Eliminar seleccionados',
              onPressed: _deleteSelected,
              icon: const Icon(Icons.delete_outline),
            ),
          if (!selectionMode)
            IconButton(
              tooltip: 'Importar equipos desde CSV',
              onPressed: () => context.go('/import?kind=teams'),
              icon: const Icon(Icons.upload_file_outlined),
            ),
          IconButton(
            tooltip: 'Actualizar',
            onPressed: state.loading
                ? null
                : () {
              ref.read(teamsProvider.notifier).load();
            },
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      bottomNavigationBar: AppPager(
        page: state.page,
        totalPages: state.totalPages,
        totalElements: state.totalElements,
        loading: state.loading,
        onPage: (page) {
          setState(() => _selectedIds.clear());
          ref.read(teamsProvider.notifier).load(page: page);
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openForm(),
        icon: const Icon(Icons.add),
        label: const Text('Nuevo equipo'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 900),
                child: AppSearchField(
                  label: 'Buscar equipo',
                  text: state.search,
                  onSearch: _search,
                ),
              ),
            ),
          ),
          Expanded(
            child: AppListBody<Team>(
              items: state.items,
              loading: state.loading,
              error: state.error,
              search: state.search,
              onRetry: () => ref.read(teamsProvider.notifier).load(),
              onRefresh: () => ref.read(teamsProvider.notifier).load(),
              onClearSearch: () => _search(''),
              accent: AppAccent.teal,
              emptyIcon: Icons.groups_outlined,
              emptyTitle: 'Aún no hay equipos',
              emptyMessage: 'Crea el primero o impórtalos todos de golpe '
                  'desde un archivo CSV.',
              emptyActionLabel: 'Crear equipo',
              onEmptyAction: () => _openForm(),
              emptySecondaryLabel: 'Importar desde CSV',
              onEmptySecondary: () => context.go('/import?kind=teams'),
              itemBuilder: (context, team) {
                return AppListCard(
                  accent: AppAccent.teal,
                  icon: team.active ? Icons.groups : Icons.pause_circle_outline,
                  title: team.name,
                  chips: [
                    AppStatusChip(
                      label: team.active ? 'Activo' : 'Inactivo',
                      icon: team.active ? Icons.check_circle_outline : Icons.pause_circle_outline,
                      tone: team.active ? AppTone.success : AppTone.neutral,
                    ),
                  ],
                  selected: _selectedIds.contains(team.id),
                  onSelectionChanged: (value) => _setSelected(team.id, value),
                  onTap: () => selectionMode
                      ? _setSelected(team.id, !_selectedIds.contains(team.id))
                      : _openForm(team: team),
                  trailing: PopupMenuButton<String>(
                    tooltip: 'Acciones del equipo',
                    onSelected: (value) async {
                      switch (value) {
                        case 'edit':
                          await _openForm(team: team);
                          break;

                        case 'blocks':
                          context.go('/blocks?scope=TEAM&ref=${team.id}&name=${Uri.encodeQueryComponent(team.name)}');
                          break;

                        case 'preferences':
                          context.go('/teams/${team.id}/preferences?name=${Uri.encodeQueryComponent(team.name)}');
                          break;

                        case 'toggle':
                          final updated = await ref
                              .read(teamsProvider.notifier)
                              .setActive(team, !team.active);

                          if (!updated && mounted) {
                            _showError();
                          }
                          break;

                        case 'delete':
                          await _deleteOne(team);
                          break;
                      }
                    },
                    itemBuilder: (_) {
                      return [
                        const PopupMenuItem<String>(
                          value: 'edit',
                          child: Row(
                            children: [
                              Icon(Icons.edit_outlined),
                              SizedBox(width: 8),
                              Text('Editar'),
                            ],
                          ),
                        ),
                        const PopupMenuItem<String>(
                          value: 'blocks',
                          child: Row(
                            children: [
                              Icon(Icons.event_busy_outlined),
                              SizedBox(width: 8),
                              Text('Bloqueos de fechas'),
                            ],
                          ),
                        ),
                        const PopupMenuItem<String>(
                          value: 'preferences',
                          child: Row(
                            children: [
                              Icon(Icons.tune),
                              SizedBox(width: 8),
                              Text('Preferencias'),
                            ],
                          ),
                        ),
                        PopupMenuItem<String>(
                          value: 'toggle',
                          child: Row(
                            children: [
                              Icon(
                                team.active
                                    ? Icons.pause_circle_outline
                                    : Icons.play_circle_outline,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                team.active ? 'Desactivar' : 'Activar',
                              ),
                            ],
                          ),
                        ),
                        const PopupMenuDivider(),
                        PopupMenuItem<String>(
                          value: 'delete',
                          child: Row(
                            children: [
                              Icon(
                                Icons.delete_outline,
                                color: Theme.of(context).colorScheme.error,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'Eliminar',
                                style: TextStyle(
                                  color: Theme.of(context).colorScheme.error,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ];
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
