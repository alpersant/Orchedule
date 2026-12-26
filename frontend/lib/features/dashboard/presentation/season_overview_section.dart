import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/layout/season_selector.dart';
import '../../../core/layout/selected_season.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/metric_card.dart';
import '../../planning/data/planning_api.dart';
import '../../planning/presentation/planning_audit_tile.dart';
import '../domain/season_overview.dart';

final seasonOverviewProvider =
    FutureProvider.autoDispose.family<SeasonOverview, String>((ref, seasonId) async {
  final api = ref.watch(planningApiProvider);
  final (plan, fields) = await (api.view(seasonId), api.fields()).wait;
  return SeasonOverview.from(plan, fields);
});

/// Where the chosen season stands, shown at the top of the dashboard. Hidden while there is no season.
class SeasonOverviewSection extends ConsumerWidget {
  const SeasonOverviewSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final season = ref.watch(currentSeasonProvider);
    if (season == null) {
      return const SizedBox.shrink();
    }

    final overview = ref.watch(seasonOverviewProvider(season.id));

    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: overview.when(
        loading: () => const LinearProgressIndicator(),
        error: (error, _) => _OverviewWarning(
          onRetry: () => ref.invalidate(seasonOverviewProvider(season.id)),
        ),
        data: (data) => SeasonOverviewView(
          data: data,
          period: SeasonSelector.period(season),
          onRefresh: () => ref.invalidate(seasonOverviewProvider(season.id)),
          onOpenSchedule: () => context.pushNamed(
            'season-schedule',
            pathParameters: {'seasonId': season.id},
          ),
        ),
      ),
    );
  }
}

class _OverviewWarning extends StatelessWidget {
  const _OverviewWarning({required this.onRetry});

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
                  'No se pudo cargar el resumen de la temporada.',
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

/// Presentation of a [SeasonOverview]: status, key figures, preparation steps and recent activity.
class SeasonOverviewView extends StatelessWidget {
  const SeasonOverviewView({
    required this.data,
    required this.period,
    required this.onOpenSchedule,
    required this.onRefresh,
    super.key,
  });

  final SeasonOverview data;
  final String period;
  final VoidCallback onOpenSchedule;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    header: true,
                    child: Text(data.seasonName, style: textTheme.headlineSmall),
                  ),
                  Text(
                    period,
                    style: textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Actualizar resumen',
              onPressed: onRefresh,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: scheme.primaryContainer,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                data.headline,
                style: textTheme.titleMedium?.copyWith(color: scheme.onPrimaryContainer),
              ),
              const SizedBox(height: 12),
              FilledButton(onPressed: onOpenSchedule, child: Text(data.actionLabel)),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _Metrics(data: data),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, constraints) {
            final steps = _StepsCard(data: data);
            final activity = _ActivityCard(entries: data.recentAudit);

            if (constraints.maxWidth >= 900) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 3, child: steps),
                  const SizedBox(width: 16),
                  Expanded(flex: 2, child: activity),
                ],
              );
            }

            return Column(children: [steps, const SizedBox(height: 16), activity]);
          },
        ),
      ],
    );
  }
}

class _Metrics extends StatelessWidget {
  const _Metrics({required this.data});

  final SeasonOverview data;

  @override
  Widget build(BuildContext context) {
    final items = [
      MetricCard(icon: Icons.groups_outlined, value: '${data.teams}', label: 'equipos'),
      MetricCard(icon: Icons.stadium_outlined, value: '${data.fields}', label: 'campos activos'),
      if (data.configured) ...[
        MetricCard(
          icon: Icons.event_available_outlined,
          value: '${data.scheduled} de ${data.games}',
          label: 'partidos con horario',
        ),
        MetricCard(
          icon: Icons.info_outline,
          value: '${data.outside}',
          label: 'fuera de preferencias',
        ),
      ],
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        const spacing = 12.0;
        final columns = constraints.maxWidth >= 800 ? 4 : 2;
        final width = (constraints.maxWidth - spacing * (columns - 1)) / columns;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [for (final item in items) SizedBox(width: width, child: item)],
        );
      },
    );
  }
}

class _StepsCard extends StatelessWidget {
  const _StepsCard({required this.data});

  final SeasonOverview data;

  static (IconData, String) _mark(SetupState state) => switch (state) {
        SetupState.done => (Icons.check_circle, 'Hecho'),
        SetupState.inProgress => (Icons.timelapse, 'En curso'),
        SetupState.todo => (Icons.radio_button_unchecked, 'Pendiente'),
      };

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final steps = data.steps;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              header: true,
              child: Text('Preparación de la temporada', style: textTheme.titleLarge),
            ),
            const SizedBox(height: 4),
            Text(
              '${data.stepsDone} de ${steps.length} pasos completados',
              style: textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(minHeight: 8, value: data.stepsDone / steps.length),
            ),
            const SizedBox(height: 8),
            for (final step in steps)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  _mark(step.state).$1,
                  color: step.state == SetupState.todo ? scheme.outline : scheme.primary,
                ),
                title: Text(step.title),
                subtitle: Text(step.detail),
                trailing: Text(
                  _mark(step.state).$2,
                  style: textTheme.labelMedium?.copyWith(color: scheme.onSurfaceVariant),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ActivityCard extends StatelessWidget {
  const _ActivityCard({required this.entries});

  final List<Map<String, dynamic>> entries;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              header: true,
              child: Text('Actividad reciente', style: textTheme.titleLarge),
            ),
            const SizedBox(height: 8),
            if (entries.isEmpty)
              const Text('Todavía no hay actividad en esta temporada.')
            else
              for (final entry in entries)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    entry['result'] == 'ERROR' || entry['result'] == 'REJECTED'
                        ? Icons.warning_amber
                        : Icons.history,
                  ),
                  title: Text(
                    (entry['operation']?.toString() ?? '').isNotEmpty
                        ? entry['operation'].toString()
                        : planningAuditAction(entry['action'].toString()),
                  ),
                  subtitle: Text(
                    '${planningAuditDate(entry['created_at'])} · '
                    '${entry['actor_name'] ?? 'Usuario no disponible'}',
                  ),
                ),
          ],
        ),
      ),
    );
  }
}
