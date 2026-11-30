import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../seasons/domain/season.dart';
import '../../seasons/presentation/seasons_controller.dart';
import '../data/audit_api.dart';
import '../domain/audit_report.dart';

/// Parámetros que identifican una consulta de auditoría.
typedef AuditQuery = ({String seasonId, bool includeDraft});

class AuditState {
  const AuditState({this.report, this.loading = false, this.error});

  final AuditReport? report;
  final bool loading;
  final String? error;
}

final auditControllerProvider =
    StateNotifierProvider.autoDispose.family<AuditController, AuditState, AuditQuery>((ref, query) {
  final controller = AuditController(ref.watch(auditRepositoryProvider), query);
  Future.microtask(controller.load);
  return controller;
});

class AuditController extends StateNotifier<AuditState> {
  AuditController(this._repository, this.query) : super(const AuditState(loading: true));

  final AuditRepository _repository;
  final AuditQuery query;

  bool _alive = true;
  int _request = 0;

  /// Recarga el informe. Solo se aplica la respuesta de la última petición lanzada.
  Future<void> load() async {
    if (!_alive) return;
    final current = ++_request;
    state = AuditState(report: state.report, loading: true);

    try {
      final report = await _repository.report(query.seasonId, includeDraft: query.includeDraft);
      if (_alive && current == _request) {
        state = AuditState(report: report);
      }
    } catch (error) {
      if (_alive && current == _request) {
        state = AuditState(report: state.report, error: AuditApi.message(error));
      }
    }
  }

  @override
  void dispose() {
    _alive = false;
    _request++;
    super.dispose();
  }
}

class AuditSeasonOption {
  const AuditSeasonOption({required this.id, required this.label});

  final String id;
  final String label;
}

const int _maxSeasonPages = 5;

/// Temporadas para el selector. Recorre como máximo [_maxSeasonPages] páginas del listado existente.
final auditSeasonOptionsProvider = FutureProvider.autoDispose<List<AuditSeasonOption>>((ref) async {
  final repository = ref.watch(seasonsRepositoryProvider);
  final options = <AuditSeasonOption>[];

  var page = 0;
  while (page < _maxSeasonPages) {
    final result = await repository.search(page: page);
    for (final season in result.items) {
      options.add(AuditSeasonOption(
        id: season.id,
        label: '${season.name} · ${seasonStatusLabel(season.status)}',
      ));
    }
    if (result.page >= result.totalPages - 1) break;
    page = result.page + 1;
  }
  return options;
});
