import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../domain/entities/competition.dart';
import '../controllers/competition_list_controller.dart';
import '../widgets/competition_action_dialogs.dart';
import '../widgets/competition_create_dialog.dart';

class CompetitionListPage extends StatefulWidget {
  const CompetitionListPage({
    super.key,
    required this.controller,
  });

  final CompetitionListController controller;

  @override
  State<CompetitionListPage> createState() => _CompetitionListPageState();
}

class _CompetitionListPageState extends State<CompetitionListPage> {
  late final TextEditingController _searchController;
  bool _showHelp = true;

  @override
  void initState() {
    super.initState();

    _searchController = TextEditingController();

    widget.controller.addListener(_onControllerChanged);
    widget.controller.load();
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerChanged);
    _searchController.dispose();

    super.dispose();
  }

  void _onControllerChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  /// Opens the seasons screen filtered by a competition, optionally asking it to open the creation form.
  void _openSeasons(Competition competition, {bool create = false}) {
    final uri = Uri(
      path: '/seasons',
      queryParameters: {
        'competitionId': competition.id,
        'competitionName': competition.name,
        if (create) 'create': '1',
      },
    );

    context.go(uri.toString());
  }

  Future<void> _createCompetition() async {
    if (widget.controller.isSaving) {
      return;
    }

    final result = await _showCreateDialog();

    if (!mounted || result == null) {
      return;
    }

    final created = await widget.controller.create(
      name: result.name,
      description: result.description,
    );

    if (!mounted) {
      return;
    }

    if (!created) {
      _showMessage('No se pudo crear la competición.');
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text(
          'Competición creada. Ahora puedes crear su primera temporada.',
        ),
        action: SnackBarAction(
          label: 'Crear temporada',
          onPressed: () => context.go('/seasons?create=1'),
        ),
      ),
    );
  }

  Future<CompetitionFormResult?> _showCreateDialog() {
    return showDialog<CompetitionFormResult>(
      context: context,
      builder: (_) => const CompetitionCreateDialog(),
    );
  }

  Future<void> _search() async {
    await widget.controller.load(
      page: 0,
      search: _searchController.text.trim(),
    );
  }

  Future<void> _clearSearch() async {
    _searchController.clear();

    await widget.controller.load(
      page: 0,
      search: '',
    );
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
      ),
    );
  }

  Future<void> _editCompetition(Competition competition) async {
    if (widget.controller.isSaving) {
      return;
    }

    final result = await showDialog<CompetitionDetailsResult>(
      context: context,
      builder: (_) => CompetitionEditDialog(
        competition: competition,
      ),
    );

    if (!mounted || result == null) {
      return;
    }

    final updated = await widget.controller.update(
      id: competition.id,
      name: result.name,
      description: result.description,
    );

    if (!mounted) {
      return;
    }

    _showMessage(
      updated
          ? 'Competición actualizada.'
          : 'No se pudo actualizar la competición.',
    );
  }

  Future<void> _duplicateCompetition(Competition competition) async {
    if (widget.controller.isSaving) {
      return;
    }

    final name = await showDialog<String>(
      context: context,
      builder: (_) => CompetitionDuplicateDialog(
        competition: competition,
      ),
    );

    if (!mounted || name == null) {
      return;
    }

    final duplicated = await widget.controller.duplicate(
      competition.id,
      name,
    );

    if (!mounted) {
      return;
    }

    _showMessage(
      duplicated
          ? 'Competición duplicada.'
          : 'No se pudo duplicar la competición.',
    );
  }

  Future<void> _deleteCompetition(Competition competition) async {
    if (widget.controller.isSaving) {
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => CompetitionDeleteDialog(
        competition: competition,
      ),
    );

    if (!mounted || confirmed != true) {
      return;
    }

    final deleted = await widget.controller.deleteOne(competition.id);

    if (!mounted) {
      return;
    }

    _showMessage(
      deleted
          ? 'Competición eliminada.'
          : 'No se pudo eliminar la competición.',
    );
  }

  Future<void> _deleteSelectedCompetitions() async {
    final controller = widget.controller;

    if (controller.isSaving || controller.isLoading) {
      return;
    }

    final count = controller.selectedIds.length;

    if (count == 0) {
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        final colors = Theme.of(dialogContext).colorScheme;

        return AlertDialog(
          title: Text(
            count == 1
                ? 'Eliminar competición seleccionada'
                : 'Eliminar $count competiciones',
          ),
          scrollable: true,
          content: Text(
            '¿Quieres eliminar definitivamente '
                '${count == 1 ? 'la competición seleccionada' : 'las $count competiciones seleccionadas'}'
                ' y su configuración propia?\n\n'
                'Los equipos y campos se conservarán.\n\n'
                'Esta acción no se puede deshacer.',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop(false);
              },
              child: const Text('Cancelar'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: colors.error,
                foregroundColor: colors.onError,
              ),
              onPressed: () {
                Navigator.of(dialogContext).pop(true);
              },
              child: Text('Eliminar $count'),
            ),
          ],
        );
      },
    );

    if (!mounted || confirmed != true) {
      return;
    }

    final result = await controller.deleteSelected();

    if (!mounted) {
      return;
    }

    if (result == null) {
      _showMessage(
        controller.errorMessage ??
            'No se pudo completar el borrado masivo.',
      );
      return;
    }

    if (result.failures.isEmpty) {
      _showMessage(
        result.deletedIds.length == 1
            ? 'Competición eliminada.'
            : '${result.deletedIds.length} competiciones eliminadas.',
      );
      return;
    }

    _showMessage(
      '${result.deletedIds.length} eliminadas. '
          '${result.failures.length} no pudieron eliminarse.',
    );

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Borrado completado con incidencias'),
          scrollable: true,
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: result.failures.map((failure) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  'Competición: ${failure.competitionId}\n'
                      'Motivo: ${failure.reason}',
                ),
              );
            }).toList(),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
              },
              child: const Text('Cerrar'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _changeCompetitionStatus(
      Competition competition, {
        required bool activate,
      }) async {
    if (widget.controller.isSaving) {
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          activate ? 'Activar competición' : 'Cerrar competición',
        ),
        content: Text(
          activate
              ? '¿Quieres activar "${competition.name}"?'
              : '¿Quieres cerrar "${competition.name}"?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(activate ? 'Activar' : 'Cerrar'),
          ),
        ],
      ),
    );

    if (!mounted || confirmed != true) {
      return;
    }

    final updated = activate
        ? await widget.controller.activate(competition.id)
        : await widget.controller.close(competition.id);

    if (!mounted) {
      return;
    }

    _showMessage(
      updated
          ? 'Estado actualizado.'
          : 'No se pudo actualizar el estado.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;

    return Scaffold(
        appBar: AppBar(
          title: Text(
            controller.selectedIds.isEmpty
                ? 'Competiciones'
                : '${controller.selectedIds.length} seleccionadas',
          ),
          actions: [
            if (controller.selectedIds.isNotEmpty) ...[
              IconButton(
                tooltip: 'Cancelar selección',
                onPressed: controller.isSaving
                    ? null
                    : () {
                  final selectedIds =
                  controller.selectedIds.toList(growable: false);

                  for (final id in selectedIds) {
                    controller.toggleSelection(id);
                  }
                },
                icon: const Icon(Icons.close),
              ),
              IconButton(
                tooltip:
                'Eliminar ${controller.selectedIds.length} seleccionadas',
                onPressed: controller.isSaving || controller.isLoading
                    ? null
                    : _deleteSelectedCompetitions,
                icon: Icon(
                  Icons.delete_sweep_outlined,
                  color: controller.isSaving || controller.isLoading
                      ? null
                      : Theme.of(context).colorScheme.error,
                ),
              ),
            ],
            IconButton(
              tooltip: 'Actualizar',
              onPressed: controller.isSaving || controller.isLoading
                  ? null
                  : () {
                controller.load();
              },
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: controller.isSaving ? null : _createCompetition,
        icon: const Icon(Icons.add),
        label: const Text('Nueva competición'),
      ),
      body: Column(
        children: [
          if (_showHelp)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
              child: _CompetitionHelpCard(
                onClose: () => setState(() => _showHelp = false),
                onOpenSeasons: () => context.go('/seasons'),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
            child: TextField(
              controller: _searchController,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) {
                _search();
              },
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search),
                hintText: 'Buscar competición',
                border: const OutlineInputBorder(),
                suffixIcon: IconButton(
                  tooltip: 'Limpiar búsqueda',
                  onPressed: _searchController.text.isEmpty
                      ? null
                      : _clearSearch,
                  icon: const Icon(Icons.clear),
                ),
              ),
            ),
          ),
          if (controller.isLoading)
            const Expanded(
              child: Center(
                child: CircularProgressIndicator(),
              ),
            )
          else if (controller.errorMessage != null)
            Expanded(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        controller.errorMessage!,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: controller.load,
                        icon: const Icon(Icons.refresh),
                        label: const Text('Reintentar'),
                      ),
                    ],
                  ),
                ),
              ),
            )
          else if (controller.items.isEmpty)
              const Expanded(
                child: Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'No hay competiciones todavía.\n'
                          'Crea la primera para empezar.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              )
            else
              Expanded(
                child: RefreshIndicator(
                  onRefresh: controller.load,
                  child: ListView.separated(
                    padding: const EdgeInsets.all(20),
                    itemCount: controller.items.length,
                    separatorBuilder: (_, __) {
                      return const SizedBox(height: 10);
                    },
                    itemBuilder: (context, index) {
                      final competition = controller.items[index];

                      return _CompetitionListItem(
                        competition: competition,
                        isSelected: controller.selectedIds.contains(competition.id),
                        enabled: !controller.isSaving && !controller.isLoading,
                        onToggleSelection: () {
                          controller.toggleSelection(competition.id);
                        },
                        onEdit: () => _editCompetition(competition),
                        onDuplicate: () => _duplicateCompetition(competition),
                        onDelete: () => _deleteCompetition(competition),
                        onActivate: () => _changeCompetitionStatus(
                          competition,
                          activate: true,
                        ),
                        onClose: () => _changeCompetitionStatus(
                          competition,
                          activate: false,
                        ),
                        onSeasons: () => _openSeasons(competition),
                        onNewSeason: () => _openSeasons(
                          competition,
                          create: true,
                        ),
                      );
                    },
                  ),
                ),
              ),
          if (!controller.isLoading && controller.totalPages > 1)
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    TextButton(
                      onPressed: controller.hasPreviousPage
                          ? () {
                        controller.load(
                          page: controller.page - 1,
                        );
                      }
                          : null,
                      child: const Text('Anterior'),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Text(
                        'Página ${controller.page + 1} '
                            'de ${controller.totalPages}',
                      ),
                    ),
                    TextButton(
                      onPressed: controller.hasNextPage
                          ? () {
                        controller.load(
                          page: controller.page + 1,
                        );
                      }
                          : null,
                      child: const Text('Siguiente'),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Explains the difference between a competition and a season.
class _CompetitionHelpCard extends StatelessWidget {
  const _CompetitionHelpCard({
    required this.onClose,
    required this.onOpenSeasons,
  });

  final VoidCallback onClose;
  final VoidCallback onOpenSeasons;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Card(
      color: scheme.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.info_outline, color: scheme.onSecondaryContainer),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Competición y temporada',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          color: scheme.onSecondaryContainer,
                        ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'La competición es la liga o torneo y guarda su configuración común '
                    '(días, horas y campos por defecto). La temporada es una edición '
                    'concreta, con fechas, donde se preparan las jornadas y se genera el '
                    'calendario. Ejemplo: "Liga de empresas" es la competición y '
                    '"Temporada 2026/2027" es su edición.',
                    style: TextStyle(color: scheme.onSecondaryContainer),
                  ),
                  const SizedBox(height: 4),
                  TextButton(
                    onPressed: onOpenSeasons,
                    child: const Text('Ir a temporadas'),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Ocultar ayuda',
              onPressed: onClose,
              icon: Icon(Icons.close, color: scheme.onSecondaryContainer),
            ),
          ],
        ),
      ),
    );
  }
}

class _CompetitionListItem extends StatelessWidget {
  const _CompetitionListItem({
    required this.competition,
    required this.isSelected,
    required this.enabled,
    required this.onToggleSelection,
    required this.onEdit,
    required this.onDuplicate,
    required this.onDelete,
    required this.onActivate,
    required this.onClose,
    required this.onSeasons,
    required this.onNewSeason,
  });

  final Competition competition;
  final bool isSelected;
  final bool enabled;

  final VoidCallback onToggleSelection;
  final VoidCallback onEdit;
  final VoidCallback onDuplicate;
  final VoidCallback onDelete;
  final VoidCallback onActivate;
  final VoidCallback onClose;
  final VoidCallback onSeasons;
  final VoidCallback onNewSeason;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final canCreateSeason = competition.status == CompetitionStatus.draft ||
        competition.status == CompetitionStatus.active;

    return Card(
      child: ListTile(
        leading: Checkbox(
          value: isSelected,
          onChanged: enabled ? (_) => onToggleSelection() : null,
        ),
        title: Text(competition.name),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            '${_statusLabel(competition.status)} · '
                '${competition.defaultDays.length} día(s) · '
                '${competition.defaultHours.length} hora(s) · '
                '${competition.defaultFieldCount} campo(s)',
          ),
        ),
        onTap: enabled ? onEdit : null,
        trailing: PopupMenuButton<String>(
          enabled: enabled,
          tooltip: 'Acciones de la competición',
          icon: const Icon(Icons.more_vert),
          onSelected: (action) {
            switch (action) {
              case 'edit':
                onEdit();
                break;
              case 'seasons':
                onSeasons();
                break;
              case 'new-season':
                onNewSeason();
                break;
              case 'duplicate':
                onDuplicate();
                break;
              case 'activate':
                onActivate();
                break;
              case 'close':
                onClose();
                break;
              case 'delete':
                onDelete();
                break;
            }
          },
          itemBuilder: (_) => [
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
              value: 'seasons',
              child: Row(
                children: [
                  Icon(Icons.event_note_outlined),
                  SizedBox(width: 8),
                  Text('Ver temporadas'),
                ],
              ),
            ),
            if (canCreateSeason)
              const PopupMenuItem<String>(
                value: 'new-season',
                child: Row(
                  children: [
                    Icon(Icons.add_circle_outline),
                    SizedBox(width: 8),
                    Text('Nueva temporada'),
                  ],
                ),
              ),
            const PopupMenuItem<String>(
              value: 'duplicate',
              child: Row(
                children: [
                  Icon(Icons.copy_outlined),
                  SizedBox(width: 8),
                  Text('Duplicar'),
                ],
              ),
            ),
            if (competition.status == CompetitionStatus.draft)
              const PopupMenuItem<String>(
                value: 'activate',
                child: Row(
                  children: [
                    Icon(Icons.play_circle_outline),
                    SizedBox(width: 8),
                    Text('Activar'),
                  ],
                ),
              ),
            if (competition.status == CompetitionStatus.active)
              const PopupMenuItem<String>(
                value: 'close',
                child: Row(
                  children: [
                    Icon(Icons.lock_outline),
                    SizedBox(width: 8),
                    Text('Cerrar'),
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
                    color: colors.error,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Eliminar',
                    style: TextStyle(color: colors.error),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _statusLabel(CompetitionStatus status) {
    return switch (status) {
      CompetitionStatus.draft => 'Borrador',
      CompetitionStatus.active => 'Activa',
      CompetitionStatus.closed => 'Cerrada',
      CompetitionStatus.archived => 'Archivada',
    };
  }
}
