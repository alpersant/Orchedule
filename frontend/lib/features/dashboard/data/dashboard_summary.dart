import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';

/// Totals shown on the home screen. A null value means that the total could not be loaded.
class DashboardSummary {
  const DashboardSummary({
    this.competitions,
    this.seasons,
    this.teams,
    this.venues,
  });

  final int? competitions;
  final int? seasons;
  final int? teams;
  final int? venues;

  bool get hasFailures =>
      competitions == null || seasons == null || teams == null || venues == null;
}

/// Loads the four totals in parallel; each request fails independently.
final dashboardSummaryProvider = FutureProvider.autoDispose<DashboardSummary>((ref) async {
  final dio = ref.watch(dioProvider);

  Future<int?> total(String path) async {
    try {
      final response = await dio.get<Map<String, dynamic>>(
        path,
        queryParameters: const {'page': 0, 'size': 1},
      );
      return (response.data?['totalElements'] as num?)?.toInt();
    } on DioException {
      return null;
    }
  }

  final results = await Future.wait<int?>([
    total('/competitions'),
    total('/v1/seasons/search'),
    total('/teams/search'),
    total('/v1/venues/search'),
  ]);

  return DashboardSummary(
    competitions: results[0],
    seasons: results[1],
    teams: results[2],
    venues: results[3],
  );
});
