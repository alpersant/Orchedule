import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_empty_state.dart';
import '../../../core/widgets/app_status_chip.dart';
import '../data/standings_api.dart';
import '../domain/standings.dart';

const double _contentWidth = 1000;

final standingsProvider =
    FutureProvider.autoDispose.family<Standings, String>((ref, seasonId) {
  return ref.watch(standingsApiProvider).standings(seasonId);
});

String _signed(int value) => value > 0 ? '+$value' : '$value';

/// Clasificación de una temporada: solo lectura, calculada por el servidor
/// con los criterios de desempate del perfil de deporte.
class StandingsPage extends ConsumerWidget {
  const StandingsPage({required this.seasonId, super.key});

  final String seasonId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final standings = ref.watch(standingsProvider(seasonId));
    return Scaffold(
      appBar: AppBar(
        title: const Text('Clasificación'),
        actions: [
          IconButton(
            tooltip: 'Actualizar',
            onPressed: () => ref.invalidate(standingsProvider(seasonId)),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: standings.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => AppEmptyState(
          icon: Icons.cloud_off_outlined,
          title: 'No se ha podido cargar la clasificación',
          message: StandingsApi.message(error),
          actionLabel: 'Reintentar',
          onAction: () => ref.invalidate(standingsProvider(seasonId)),
          accent: AppAccent.orange,
        ),
        data: (data) => _Content(data: data),
      ),
    );
  }
}

class _Content extends StatelessWidget {
  const _Content({required this.data});

  final Standings data;

  @override
  Widget build(BuildContext context) {
    if (!data.hasResults) {
      return AppEmptyState(
        icon: Icons.leaderboard_outlined,
        title: 'Aún no hay resultados',
        message: data.gamesTotal == 0
            ? 'La temporada todavía no tiene partidos.'
            : 'La clasificación aparecerá cuando se registre el primer '
                'resultado.',
        accent: AppAccent.green,
      );
    }
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _contentWidth),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 12,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (data.profileName.isNotEmpty)
                    AppStatusChip(
                      label: data.profileName,
                      icon: Icons.sports_score,
                      tone: AppTone.info,
                    ),
                  Text(
                    '${data.gamesWithResult} de ${data.gamesTotal} partidos '
                    'con resultado',
                    style: textTheme.bodyMedium
                        ?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Card(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: _Table(data: data),
                ),
              ),
              const SizedBox(height: 12),
              _Legend(data: data),
            ],
          ),
        ),
      ),
    );
  }
}

DataColumn _column(String label, String tooltip) => DataColumn(
      numeric: true,
      label: Tooltip(message: tooltip, child: Text(label)),
    );

class _Table extends StatelessWidget {
  const _Table({required this.data});

  final Standings data;

  @override
  Widget build(BuildContext context) {
    return DataTable(
      columnSpacing: 20,
      columns: [
        const DataColumn(label: Text('#')),
        const DataColumn(label: Text('Equipo')),
        _column('PJ', 'Partidos jugados'),
        _column('G', 'Ganados'),
        if (data.drawsAllowed) _column('E', 'Empatados'),
        _column('P', 'Perdidos'),
        _column('DIF', 'Diferencia de ${data.scoreLabel.toLowerCase()}'),
        _column('Pts', 'Puntos'),
      ],
      rows: [
        for (final row in data.rows)
          DataRow(
            cells: [
              DataCell(
                Semantics(
                  label: row.tied
                      ? 'Puesto ${row.rank}, empatado'
                      : 'Puesto ${row.rank}',
                  excludeSemantics: true,
                  child: Text('${row.rank}${row.tied ? '=' : ''}'),
                ),
              ),
              DataCell(
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 240),
                  child: Text(row.teamName, overflow: TextOverflow.ellipsis),
                ),
              ),
              DataCell(Text('${row.played}')),
              DataCell(Text('${row.won}')),
              if (data.drawsAllowed) DataCell(Text('${row.drawn}')),
              DataCell(Text('${row.lost}')),
              DataCell(Text(_signed(row.scoreDifference))),
              DataCell(
                Text(
                  '${row.points}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
      ],
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.data});

  final Standings data;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context)
        .textTheme
        .bodySmall
        ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant);
    final parts = <String>[
      'PJ partidos jugados',
      'G ganados',
      if (data.drawsAllowed) 'E empatados',
      'P perdidos',
      'DIF diferencia de ${data.scoreLabel.toLowerCase()}',
      'Pts puntos',
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(parts.join(' · '), style: style),
        if (data.hasTies)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              '= Empatados en todos los criterios de desempate: comparten '
              'puesto.',
              style: style,
            ),
          ),
      ],
    );
  }
}
