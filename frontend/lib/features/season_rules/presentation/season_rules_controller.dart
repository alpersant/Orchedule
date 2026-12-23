import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../data/season_rules_api.dart';
import '../domain/season_rules.dart';
import '../domain/season_rules_repository.dart';

final seasonRulesRepositoryProvider = Provider<SeasonRulesRepository>(
  (ref) => SeasonRulesApi(ref.watch(dioProvider)),
);

final seasonRulesControllerProvider = StateNotifierProvider.autoDispose
    .family<SeasonRulesController, SeasonRulesState, String>((ref, seasonId) {
  return SeasonRulesController(ref.watch(seasonRulesRepositoryProvider), seasonId)..load();
});

class SeasonRulesState {
  const SeasonRulesState({
    this.overview,
    this.loading = false,
    this.saving = false,
    this.noCalendar = false,
    this.error,
  });

  final RulesOverview? overview;
  final bool loading;
  final bool saving;

  /// The season exists but has no calendar yet, so it has no rules to edit.
  final bool noCalendar;
  final String? error;
}

class SeasonRulesController extends StateNotifier<SeasonRulesState> {
  SeasonRulesController(this._repository, this.seasonId)
      : super(const SeasonRulesState(loading: true));

  final SeasonRulesRepository _repository;
  final String seasonId;
  bool _alive = true;

  void _emit(SeasonRulesState next) {
    if (_alive) {
      state = next;
    }
  }

  Future<void> load() async {
    _emit(SeasonRulesState(overview: state.overview, loading: true));

    try {
      final overview = await _repository.overview(seasonId);
      _emit(SeasonRulesState(overview: overview));
    } on DioException catch (error) {
      if (error.response?.statusCode == 404) {
        _emit(const SeasonRulesState(noCalendar: true));
        return;
      }
      _emit(SeasonRulesState(overview: state.overview, error: describeError(error)));
    } catch (_) {
      _emit(SeasonRulesState(overview: state.overview, error: describeError(Object())));
    }
  }

  Future<bool> saveDefaults({required int restHours, required int matchesPerWeek}) {
    return _write(
      () => _repository.saveDefaults(
        seasonId,
        restHours: restHours,
        matchesPerWeek: matchesPerWeek,
      ),
    );
  }

  Future<bool> saveTeamRule(
    String teamId, {
    required int restHours,
    required int matchesPerWeek,
  }) {
    return _write(
      () => _repository.saveTeamRule(
        seasonId,
        teamId,
        restHours: restHours,
        matchesPerWeek: matchesPerWeek,
      ),
    );
  }

  Future<bool> removeTeamRule(String teamId) {
    return _write(() => _repository.removeTeamRule(seasonId, teamId));
  }

  Future<bool> _write(Future<void> Function() action) async {
    if (state.saving || state.loading) {
      return false;
    }

    _emit(SeasonRulesState(overview: state.overview, saving: true));

    try {
      await action();
    } catch (error) {
      _emit(SeasonRulesState(overview: state.overview, error: describeError(error)));
      return false;
    }

    // The write is committed; a failed refresh must not report it as failed.
    try {
      final overview = await _repository.overview(seasonId);
      _emit(SeasonRulesState(overview: overview));
    } catch (_) {
      _emit(SeasonRulesState(overview: state.overview));
    }

    return true;
  }

  /// Turns an API error into a message for the user, preferring the server's own explanation.
  static String describeError(Object error) {
    if (error is DioException) {
      final status = error.response?.statusCode;
      final body = error.response?.data;

      if (status == 401 || status == 403) {
        return 'No tienes permisos para cambiar las reglas.';
      }

      if (body is Map) {
        final errors = body['errors'];
        if (errors is List && errors.isNotEmpty) {
          final first = errors.first;
          if (first is Map && first['message'] is String) {
            return first['message'] as String;
          }
        }
        final detail = body['detail'] ?? body['message'];
        if (detail is String && detail.isNotEmpty) {
          return detail;
        }
      }

      if (status == 404) {
        return 'No se encontró la temporada o el equipo. Actualiza la pantalla.';
      }
      if (status == null) {
        return 'No se pudo contactar con el servidor.';
      }
    }

    return 'No se pudo completar la operación. Inténtalo de nuevo.';
  }

  @override
  void dispose() {
    _alive = false;
    super.dispose();
  }
}
