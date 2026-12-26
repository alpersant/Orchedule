import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../data/dashboard_summary.dart';
import 'season_overview_section.dart';

/// Home screen: where the user is, what to do next, and shortcuts to the main areas.
class DashboardPage extends ConsumerWidget {
  const DashboardPage({super.key});

  static String _greeting() {
    final hour = DateTime.now().hour;

    if (hour < 6) return 'Buenas noches';
    if (hour < 13) return 'Buenos días';
    if (hour < 21) return 'Buenas tardes';
    return 'Buenas noches';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(dashboardSummaryProvider);
    final data = summary.valueOrNull;

    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(dashboardSummaryProvider);
            await ref.read(dashboardSummaryProvider.future);
          },
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1100),
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  _Hero(greeting: _greeting()),
                  const SizedBox(height: 16),
                  const SeasonOverviewSection(),
                  const SizedBox(height: 8),
                  if (summary.isLoading) const LinearProgressIndicator(),
                  if (summary.hasError || (data?.hasFailures ?? false))
                    _LoadWarning(onRetry: () => ref.invalidate(dashboardSummaryProvider)),
                  _SectionTitle('Tu espacio de trabajo'),
                  _StatGrid(data: data),
                  const SizedBox(height: 24),
                  _SectionTitle('Primeros pasos'),
                  _Steps(data: data),
                  const SizedBox(height: 24),
                  _SectionTitle('Accesos rápidos'),
                  const _QuickActions(),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      header: true,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 8, 4, 12),
        child: Text(
          text,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
              ),
        ),
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.greeting});

  final String greeting;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: scheme.primaryContainer,
        borderRadius: BorderRadius.circular(28),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    '$greeting 👋',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          color: scheme.onPrimaryContainer,
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Organiza competiciones justas en pocos pasos: configura, '
                  'importa tus datos y genera el calendario.',
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                        color: scheme.onPrimaryContainer,
                      ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          ExcludeSemantics(
            child: Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: scheme.tertiaryContainer,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.emoji_events,
                size: 40,
                color: scheme.onTertiaryContainer,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LoadWarning extends StatelessWidget {
  const _LoadWarning({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final pair = AppColors.of(context).warning;

    return Semantics(
      liveRegion: true,
      child: Card(
        color: pair.container,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Icon(Icons.cloud_off_outlined, color: pair.onContainer),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'No se han podido cargar todos los datos.',
                  style: TextStyle(color: pair.onContainer),
                ),
              ),
              TextButton(
                onPressed: onRetry,
                child: Text('Reintentar', style: TextStyle(color: pair.onContainer)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatGrid extends StatelessWidget {
  const _StatGrid({required this.data});

  final DashboardSummary? data;

  @override
  Widget build(BuildContext context) {
    final stats = [
      _StatData('Competiciones', data?.competitions, Icons.emoji_events, AppAccent.violet, '/competitions'),
      _StatData('Temporadas', data?.seasons, Icons.calendar_month, AppAccent.pink, '/seasons'),
      _StatData('Equipos', data?.teams, Icons.groups, AppAccent.teal, '/teams'),
      _StatData('Instalaciones', data?.venues, Icons.stadium, AppAccent.orange, '/venues'),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        const spacing = 12.0;
        final columns = constraints.maxWidth >= 800 ? 4 : 2;
        final width = (constraints.maxWidth - spacing * (columns - 1)) / columns;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final stat in stats)
              SizedBox(width: width, child: _StatCard(data: stat)),
          ],
        );
      },
    );
  }
}

class _StatData {
  const _StatData(this.label, this.value, this.icon, this.accent, this.path);

  final String label;
  final int? value;
  final IconData icon;
  final AppAccent accent;
  final String path;
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.data});

  final _StatData data;

  @override
  Widget build(BuildContext context) {
    final pair = AppColors.of(context).accent(data.accent);
    final valueText = data.value?.toString() ?? '–';

    return Semantics(
      button: true,
      label: '${data.label}: ${data.value ?? 'sin datos'}. Abrir',
      excludeSemantics: true,
      onTap: () => context.go(data.path),
      child: Material(
        color: pair.container,
        borderRadius: BorderRadius.circular(24),
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: () => context.go(data.path),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 120),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(data.icon, color: pair.onContainer, size: 28),
                  const SizedBox(height: 12),
                  Text(
                    valueText,
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                          color: pair.onContainer,
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                  Text(
                    data.label,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          color: pair.onContainer,
                        ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Step {
  const _Step(this.title, this.subtitle, this.path, {this.done});

  final String title;
  final String subtitle;
  final String path;

  /// Null when the app cannot tell whether the step is complete.
  final bool? done;
}

class _Steps extends StatelessWidget {
  const _Steps({required this.data});

  final DashboardSummary? data;

  @override
  Widget build(BuildContext context) {
    final steps = [
      _Step('Crea una competición', 'Es la liga o torneo y guarda la configuración común.',
          '/competitions',
          done: data == null || data!.competitions == null ? null : data!.competitions! > 0),
      _Step('Crea su temporada', 'Una edición con fechas, donde se genera el calendario.',
          '/seasons?create=1',
          done: data == null || data!.seasons == null ? null : data!.seasons! > 0),
      _Step('Añade tus equipos', 'Uno a uno o importando un archivo CSV.', '/teams',
          done: data == null || data!.teams == null ? null : data!.teams! > 0),
      _Step('Añade instalaciones y campos', 'Dónde se jugarán los partidos.', '/venues',
          done: data == null || data!.venues == null ? null : data!.venues! > 0),
      const _Step('Carga las preferencias de los equipos',
          'Días y horas preferidos, desde un archivo CSV.', '/import?kind=preferences'),
      const _Step('Configura la disponibilidad y genera el calendario',
          'Desde la temporada: disponibilidad semanal y preparación de jornadas.', '/seasons'),
    ];

    final tracked = steps.where((s) => s.done != null).toList();
    final completed = tracked.where((s) => s.done == true).length;
    final nextIndex = steps.indexWhere((s) => s.done == false);
    final scheme = Theme.of(context).colorScheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (tracked.isNotEmpty) ...[
              Text('$completed de ${tracked.length} pasos básicos completados'),
              const SizedBox(height: 8),
              Semantics(
                label: 'Progreso de los primeros pasos: $completed de ${tracked.length}',
                child: ExcludeSemantics(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      minHeight: 10,
                      value: tracked.isEmpty ? 0 : completed / tracked.length,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
            ],
            for (var i = 0; i < steps.length; i++)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  steps[i].done == true
                      ? Icons.check_circle
                      : Icons.radio_button_unchecked,
                  color: steps[i].done == true ? scheme.primary : scheme.outline,
                ),
                title: Text(
                  '${i + 1}. ${steps[i].title}',
                  style: TextStyle(
                    fontWeight: i == nextIndex ? FontWeight.w800 : FontWeight.w600,
                  ),
                ),
                subtitle: Text(
                  steps[i].done == true
                      ? 'Completado. ${steps[i].subtitle}'
                      : steps[i].subtitle,
                ),
                trailing: i == nextIndex
                    ? FilledButton(
                        onPressed: () => context.go(steps[i].path),
                        child: const Text('Hacer ahora'),
                      )
                    : const Icon(Icons.chevron_right),
                onTap: () => context.go(steps[i].path),
              ),
          ],
        ),
      ),
    );
  }
}

class _QuickActions extends StatelessWidget {
  const _QuickActions();

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: [
        FilledButton.tonalIcon(
          onPressed: () => context.go('/competitions'),
          icon: const Icon(Icons.emoji_events_outlined),
          label: const Text('Competiciones'),
        ),
        FilledButton.tonalIcon(
          onPressed: () => context.go('/seasons?create=1'),
          icon: const Icon(Icons.add_circle_outline),
          label: const Text('Nueva temporada'),
        ),
        FilledButton.tonalIcon(
          onPressed: () => context.go('/import?kind=teams'),
          icon: const Icon(Icons.upload_file_outlined),
          label: const Text('Importar equipos'),
        ),
        FilledButton.tonalIcon(
          onPressed: () => context.go('/schedules'),
          icon: const Icon(Icons.event_note_outlined),
          label: const Text('Ver calendarios'),
        ),
        FilledButton.tonalIcon(
          onPressed: () => context.go('/audit'),
          icon: const Icon(Icons.fact_check_outlined),
          label: const Text('Auditoría'),
        ),
      ],
    );
  }
}
