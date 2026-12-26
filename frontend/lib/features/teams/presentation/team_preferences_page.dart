import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/layout/selected_season.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_empty_state.dart';
import '../data/team_preferences_api.dart';
import '../domain/preference_draft.dart';
import 'team_preferences_editor.dart';

/// Day and hour preferences of one team in the competition of the chosen season.
class TeamPreferencesPage extends ConsumerWidget {
  const TeamPreferencesPage({required this.teamId, this.teamName, super.key});

  final String teamId;
  final String? teamName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final season = ref.watch(currentSeasonProvider);
    final loadingSeasons = ref.watch(seasonChoicesProvider).isLoading;
    final competitionId = season?.competitionId;

    Widget body;
    if (competitionId == null) {
      body = loadingSeasons
          ? const Center(child: CircularProgressIndicator())
          : AppEmptyState(
              icon: Icons.calendar_month_outlined,
              title: season == null ? 'Elige una temporada' : 'Esta temporada no tiene competición',
              message: 'Las preferencias se guardan por competición. '
                  'Elige en el menú una temporada que pertenezca a una.',
              accent: AppAccent.orange,
            );
    } else {
      final key = (teamId: teamId, competitionId: competitionId);
      body = ref.watch(preferenceBundleProvider(key)).when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, _) => AppEmptyState(
              icon: Icons.cloud_off_outlined,
              title: 'No se han podido cargar las preferencias',
              message: TeamPreferencesApi.message(error),
              actionLabel: 'Reintentar',
              onAction: () => ref.invalidate(preferenceBundleProvider(key)),
              accent: AppAccent.orange,
            ),
            data: (bundle) => TeamPreferencesEditor(
              teamName: teamName ?? 'Equipo',
              competitionName: bundle.competitionName,
              initial: bundle.draft,
              onSave: (draft) async {
                try {
                  await ref
                      .read(teamPreferencesApiProvider)
                      .save(teamId, draft.toRequest(competitionId));
                } on DioException catch (error) {
                  throw PreferenceSaveException(TeamPreferencesApi.message(error));
                }
              },
            ),
          );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Preferencias del equipo'),
        leading: IconButton(
          tooltip: 'Volver a equipos',
          onPressed: () => context.go('/teams'),
          icon: const Icon(Icons.arrow_back),
        ),
      ),
      body: body,
    );
  }
}
