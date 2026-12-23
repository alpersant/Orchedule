import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_list_body.dart';
import '../../../core/widgets/app_list_card.dart';
import '../../../core/widgets/app_pager.dart';
import '../../../core/widgets/app_search_field.dart';
import '../../../core/widgets/app_status_chip.dart';
import '../../seasons/domain/season.dart';
import '../../seasons/presentation/seasons_controller.dart';

/// Hub of the "Calendarios" destination: pick a season and jump straight to what you need to do with it.
class SchedulesPage extends ConsumerWidget {
  const SchedulesPage({super.key});

  void _openSchedule(BuildContext context, Season season) {
    context.pushNamed('season-schedule', pathParameters: {'seasonId': season.id});
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(seasonsProvider);
    final controller = ref.read(seasonsProvider.notifier);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Calendarios de partidos'),
        actions: [
          IconButton(
            tooltip: 'Actualizar',
            onPressed: state.loading ? null : () => controller.load(),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      bottomNavigationBar: AppPager(
        page: state.page,
        totalPages: state.totalPages,
        totalElements: state.total,
        loading: state.loading,
        onPage: (page) => controller.load(page: page),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 900),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(bottom: 12),
                      child: Text(
                        'Elige una temporada para consultar o planificar sus partidos.',
                      ),
                    ),
                    AppSearchField(
                      label: 'Buscar temporada',
                      text: controller.search,
                      onSearch: (value) {
                        controller.search = value;
                        controller.load(page: 0);
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: AppListBody<Season>(
              items: state.items,
              loading: state.loading,
              error: state.error,
              search: controller.search,
              onRetry: controller.load,
              onRefresh: controller.load,
              onClearSearch: () {
                controller.search = '';
                controller.load(page: 0);
              },
              accent: AppAccent.blue,
              bottomPadding: 24,
              emptyIcon: Icons.event_note_outlined,
              emptyTitle: 'Aún no hay temporadas',
              emptyMessage: 'El calendario se genera dentro de una temporada. '
                  'Crea una para empezar a planificar.',
              emptyActionLabel: 'Crear temporada',
              onEmptyAction: () => context.go('/seasons?create=1'),
              itemBuilder: (context, season) {
                final (label, icon, tone) = switch (season.status) {
                  SeasonStatus.draft => ('Borrador', Icons.edit_note, AppTone.info),
                  SeasonStatus.active =>
                    ('Activa', Icons.check_circle_outline, AppTone.success),
                  SeasonStatus.closed => ('Cerrada', Icons.lock_outline, AppTone.neutral),
                };

                return AppListCard(
                  accent: AppAccent.blue,
                  icon: Icons.event_note,
                  title: season.name,
                  subtitle:
                      '${dateOnly(season.startDate)} — ${dateOnly(season.endDate)}',
                  chips: [
                    AppStatusChip(label: label, icon: icon, tone: tone),
                    const AppStatusChip(
                      label: 'Toca para abrir el calendario',
                      icon: Icons.touch_app_outlined,
                    ),
                  ],
                  onTap: () => _openSchedule(context, season),
                  trailing: PopupMenuButton<String>(
                    tooltip: 'Acciones de la temporada',
                    onSelected: (action) {
                      switch (action) {
                        case 'schedule':
                          _openSchedule(context, season);
                          break;
                        case 'availability':
                          context.push('/seasons/${season.id}/availability');
                          break;
                        case 'readiness':
                          context.push('/seasons/${season.id}/readiness');
                          break;
                        case 'rules':
                          context.push('/seasons/${season.id}/rules');
                          break;
                        case 'audit':
                          context.go(
                            Uri(
                              path: '/audit',
                              queryParameters: {'seasonId': season.id},
                            ).toString(),
                          );
                          break;
                      }
                    },
                    itemBuilder: (_) => [
                      const PopupMenuItem(
                        value: 'schedule',
                        child: Row(
                          children: [
                            Icon(Icons.event_note_outlined),
                            SizedBox(width: 8),
                            Flexible(child: Text('Abrir calendario')),
                          ],
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'availability',
                        child: Row(
                          children: [
                            Icon(Icons.stadium_outlined),
                            SizedBox(width: 8),
                            Flexible(child: Text('Disponibilidad semanal')),
                          ],
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'rules',
                        child: Row(
                          children: [
                            Icon(Icons.rule_folder_outlined),
                            SizedBox(width: 12),
                            Flexible(child: Text('Reglas de la temporada')),
                          ],
                        ),
                      ),
                      if (season.status == SeasonStatus.active)
                        const PopupMenuItem(
                          value: 'readiness',
                          child: Row(
                            children: [
                              Icon(Icons.rule),
                              SizedBox(width: 8),
                              Flexible(child: Text('Preparar jornada')),
                            ],
                          ),
                        ),
                      const PopupMenuItem(
                        value: 'audit',
                        child: Row(
                          children: [
                            Icon(Icons.fact_check_outlined),
                            SizedBox(width: 8),
                            Flexible(child: Text('Ver auditoría')),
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
