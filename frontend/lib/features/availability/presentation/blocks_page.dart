import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_list_body.dart';
import '../../../core/widgets/app_list_card.dart';
import '../../../core/widgets/app_status_chip.dart';
import '../domain/availability_block.dart';
import 'block_form_page.dart';
import 'block_format.dart';
import 'blocks_controller.dart';

/// Blocks of dates of teams and venues. When opened from a team or a venue it shows only the blocks of that one.
class BlocksPage extends ConsumerWidget {
  const BlocksPage({this.scope, this.referenceId, this.referenceName, super.key});

  final BlockScope? scope;
  final String? referenceId;
  final String? referenceName;

  bool get _focused => scope != null && referenceId != null && referenceId!.isNotEmpty;

  Future<void> _openForm(BuildContext context, {AvailabilityBlock? block}) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => BlockFormPage(
          block: block,
          scope: _focused ? scope : null,
          referenceId: _focused ? referenceId : null,
        ),
      ),
    );

    if (saved == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Bloqueo guardado. Las jornadas ya generadas no se recalculan solas: regenera las que afecte.',
          ),
        ),
      );
    }
  }

  Future<void> _toggle(BuildContext context, WidgetRef ref, BlockRow row) async {
    final removing = row.block.active;
    final period = blockPeriodText(row.block.startAt.toLocal(), row.block.endAt.toLocal());

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(removing ? 'Quitar bloqueo' : 'Reactivar bloqueo'),
        content: Text(
          removing
              ? '¿Quitar el bloqueo de "${row.name}"?\n\n$period\n\n'
                  'Esas fechas volverán a estar disponibles para el calendario. '
                  'Las jornadas ya generadas no cambian hasta que las regeneres.'
              : '¿Volver a bloquear "${row.name}"?\n\n$period\n\n'
                  'Si ya hay partidos asignados en esas fechas, seguirán ahí hasta que regeneres la jornada.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(removing ? 'Quitar bloqueo' : 'Reactivar'),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) {
      return;
    }

    final error = await ref.read(blocksProvider.notifier).setActive(row.block, !removing);

    if (error != null && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error)));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(blocksProvider);
    final controller = ref.read(blocksProvider.notifier);
    final rows = state.visible(
      focusScope: _focused ? scope : null,
      focusReference: _focused ? referenceId : null,
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(_focused ? 'Bloqueos de ${referenceName ?? 'este elemento'}' : 'Bloqueos'),
        actions: [
          IconButton(
            tooltip: 'Actualizar',
            onPressed: state.loading ? null : controller.load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openForm(context),
        icon: const Icon(Icons.add),
        label: const Text('Nuevo bloqueo'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 900),
                child: _focused
                    ? Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          onPressed: () => context.go('/blocks'),
                          icon: const Icon(Icons.list_alt_outlined),
                          label: const Text('Ver los bloqueos de todos'),
                        ),
                      )
                    : Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          ChoiceChip(
                            label: const Text('Todos'),
                            selected: state.scope == null,
                            onSelected: (_) => controller.setScope(null),
                          ),
                          for (final option in BlockScope.values)
                            ChoiceChip(
                              label: Text(option == BlockScope.team ? 'Equipos' : 'Instalaciones'),
                              selected: state.scope == option,
                              onSelected: (_) => controller.setScope(option),
                            ),
                          FilterChip(
                            label: const Text('Incluir quitados'),
                            selected: state.showRemoved,
                            onSelected: controller.setShowRemoved,
                          ),
                        ],
                      ),
              ),
            ),
          ),
          if (state.error != null && rows.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
              child: Text(state.error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ),
          Expanded(
            child: AppListBody<BlockRow>(
              items: rows,
              loading: state.loading,
              error: state.error,
              search: '',
              onRetry: controller.load,
              onRefresh: controller.load,
              onClearSearch: () {},
              accent: AppAccent.pink,
              emptyIcon: Icons.event_available_outlined,
              emptyTitle: 'No hay bloqueos',
              emptyMessage: 'Un bloqueo cierra unas fechas para un equipo o una instalación: '
                  'el calendario no programará partidos en ellas.',
              emptyActionLabel: 'Nuevo bloqueo',
              onEmptyAction: () => _openForm(context),
              itemBuilder: (context, row) {
                final block = row.block;
                final reason = block.reason;

                return AppListCard(
                  accent: AppAccent.pink,
                  icon: block.active ? Icons.event_busy : Icons.event_available,
                  title: row.name,
                  subtitle: blockPeriodText(block.startAt.toLocal(), block.endAt.toLocal()),
                  chips: [
                    AppStatusChip(
                      label: block.scope.label,
                      icon: block.scope == BlockScope.team ? Icons.groups_outlined : Icons.stadium_outlined,
                      tone: AppTone.info,
                    ),
                    AppStatusChip(
                      label: block.active ? 'Bloqueado' : 'Quitado',
                      icon: block.active ? Icons.block : Icons.undo,
                      tone: block.active ? AppTone.warning : AppTone.neutral,
                    ),
                    if (reason != null) AppStatusChip(label: reason, icon: Icons.notes, tone: AppTone.neutral),
                  ],
                  onTap: state.loading ? null : () => _openForm(context, block: block),
                  trailing: PopupMenuButton<String>(
                    tooltip: 'Acciones del bloqueo',
                    onSelected: (value) async {
                      switch (value) {
                        case 'edit':
                          await _openForm(context, block: block);
                        case 'toggle':
                          await _toggle(context, ref, row);
                      }
                    },
                    itemBuilder: (_) => [
                      const PopupMenuItem<String>(
                        value: 'edit',
                        child: Row(
                          children: [Icon(Icons.edit_outlined), SizedBox(width: 8), Text('Editar')],
                        ),
                      ),
                      PopupMenuItem<String>(
                        value: 'toggle',
                        child: Row(
                          children: [
                            Icon(block.active ? Icons.undo : Icons.block),
                            const SizedBox(width: 8),
                            Text(block.active ? 'Quitar bloqueo' : 'Reactivar bloqueo'),
                          ],
                        ),
                      ),
                    ],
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
