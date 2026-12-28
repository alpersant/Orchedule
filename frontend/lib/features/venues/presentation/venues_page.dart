import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_list_body.dart';
import '../../../core/widgets/app_list_card.dart';
import '../../../core/widgets/app_pager.dart';
import '../../../core/widgets/app_search_field.dart';
import '../../../core/widgets/app_status_chip.dart';
import '../domain/venue.dart';
import 'venue_form_page.dart';
import 'venues_controller.dart';
import '../../fields/presentation/venue_fields_page.dart';

class VenuesPage extends ConsumerWidget {
  const VenuesPage({super.key});

  Future<void> _openFields(BuildContext context, Venue venue) async {
    final id = venue.id;
    if (id == null || id.isEmpty) { return; }
    await Navigator.of(context).push<void>(MaterialPageRoute(
      builder: (_) => VenueFieldsPage(venueId: id, venueName: venue.name,
        venueActive: venue.active),
    ));
  }

  Future<void> _openForm(
      BuildContext context, {
        Venue? venue,
      }) async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => VenueFormPage(
          venue: venue,
        ),
      ),
    );
  }

  Future<void> _confirmDelete(
      BuildContext context,
      WidgetRef ref,
      Venue venue,
      ) async {
    final venueId = venue.id;

    if (venueId == null || venueId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('La instalación no tiene identificador.'),
        ),
      );

      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Eliminar instalación'),
          content: Text(
            '¿Quieres eliminar definitivamente la instalación '
                '"${venue.name}"?\n\n'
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
                backgroundColor: Theme.of(
                  dialogContext,
                ).colorScheme.error,
                foregroundColor: Theme.of(
                  dialogContext,
                ).colorScheme.onError,
              ),
              onPressed: () {
                Navigator.of(dialogContext).pop(true);
              },
              child: const Text('Eliminar'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !context.mounted) {
      return;
    }

    final deleted = await ref
        .read(venuesProvider.notifier)
        .deleteById(venueId);

    if (!context.mounted) {
      return;
    }

    if (deleted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '"${venue.name}" se ha eliminado correctamente.',
          ),
        ),
      );

      return;
    }

    final error = ref.read(venuesProvider).error;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          error ?? 'No se ha podido eliminar la instalación.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(venuesProvider);
    final controller = ref.read(venuesProvider.notifier);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Instalaciones'),
        actions: [
          IconButton(
            tooltip: 'Actualizar',
            onPressed: state.loading ? null : controller.load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      bottomNavigationBar: AppPager(
        page: state.page,
        totalPages: state.totalPages,
        totalElements: state.totalElements,
        loading: state.loading,
        onPage: (page) => controller.load(page: page),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openForm(context),
        icon: const Icon(Icons.add),
        label: const Text('Nueva instalación'),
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
                  label: 'Buscar instalación',
                  text: state.search,
                  onSearch: (text) => controller.load(page: 0, search: text),
                ),
              ),
            ),
          ),
          Expanded(
            child: AppListBody<Venue>(
              items: state.items,
              loading: state.loading,
              error: state.error,
              search: state.search,
              onRetry: controller.load,
              onRefresh: controller.load,
              onClearSearch: () => controller.load(page: 0, search: ''),
              accent: AppAccent.orange,
              emptyIcon: Icons.stadium_outlined,
              emptyTitle: 'Aún no hay instalaciones',
              emptyMessage: 'Una instalación agrupa los campos donde se juegan '
                  'los partidos. Crea la primera y añade sus campos.',
              emptyActionLabel: 'Crear instalación',
              onEmptyAction: () => _openForm(context),
              itemBuilder: (context, venue) {
                final details = [
                  venue.city,
                  if (venue.address?.isNotEmpty == true) venue.address!,
                  if (venue.capacity != null) 'Capacidad: ${venue.capacity}',
                ].join(' · ');

                return AppListCard(
                  accent: AppAccent.orange,
                  icon: venue.active ? Icons.stadium : Icons.pause,
                  title: venue.name,
                  subtitle: details,
                  chips: [
                    AppStatusChip(
                      label: venue.active ? 'Activa' : 'Inactiva',
                      icon: venue.active
                          ? Icons.check_circle_outline
                          : Icons.pause_circle_outline,
                      tone: venue.active ? AppTone.success : AppTone.neutral,
                    ),
                    const AppStatusChip(
                      label: 'Toca para gestionar sus campos',
                      icon: Icons.sports_soccer,
                      tone: AppTone.info,
                    ),
                  ],
                  onTap: state.loading ? null : () => _openFields(context, venue),
                  trailing: PopupMenuButton<String>(
                    tooltip: 'Acciones de la instalación',
                    onSelected: (value) async {
                      switch (value) {
                        case 'blocks':
                          final venueId = venue.id;
                          if (venueId != null) {
                            context.go('/blocks?scope=VENUE&ref=$venueId&name=${Uri.encodeQueryComponent(venue.name)}');
                          }

                        case 'fields':
                          await _openFields(context, venue);

                        case 'edit':
                          await _openForm(
                            context,
                            venue: venue,
                          );

                        case 'toggle':
                          await controller.setActive(
                            venue,
                            !venue.active,
                          );

                        case 'delete':
                          await _confirmDelete(
                            context,
                            ref,
                            venue,
                          );
                      }
                    },
                    itemBuilder: (_) {
                      return [
                        const PopupMenuItem(
                          value: 'fields',
                          child: Row(
                            children: [
                              Icon(Icons.sports_soccer),
                              SizedBox(width: 8),
                              Text('Gestionar campos'),
                            ],
                          ),
                        ),
                        const PopupMenuItem(
                          value: 'blocks',
                          child: Row(
                            children: [
                              Icon(Icons.event_busy_outlined),
                              SizedBox(width: 8),
                              Text('Bloqueos de fechas'),
                            ],
                          ),
                        ),
                        const PopupMenuItem(
                          value: 'edit',
                          child: Row(
                            children: [
                              Icon(Icons.edit_outlined),
                              SizedBox(width: 8),
                              Text('Editar'),
                            ],
                          ),
                        ),
                        PopupMenuItem(
                          value: 'toggle',
                          child: Row(
                            children: [
                              Icon(
                                venue.active
                                    ? Icons.pause_circle_outline
                                    : Icons.play_circle_outline,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                venue.active ? 'Desactivar' : 'Activar',
                              ),
                            ],
                          ),
                        ),
                        const PopupMenuDivider(),
                        PopupMenuItem(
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
