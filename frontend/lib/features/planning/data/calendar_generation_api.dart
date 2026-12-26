import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';

final calendarGenerationApiProvider = Provider<CalendarGenerationApi>((ref) {
  return CalendarGenerationApi(ref.watch(dioProvider));
});

/// A background generation of the whole calendar of a season.
class CalendarGenerationJob {
  const CalendarGenerationJob({
    required this.id,
    required this.seasonId,
    required this.status,
    required this.seen,
    this.rounds,
    this.placed,
    this.pending,
    this.outsidePreferences,
    this.optimal,
    this.legacyEngine,
    this.solveSeconds,
    this.message,
  });

  final String id;
  final String seasonId;

  /// QUEUED, RUNNING, SUCCEEDED or FAILED.
  final String status;
  final bool seen;
  final int? rounds;
  final int? placed;
  final int? pending;
  final int? outsidePreferences;
  final bool? optimal;
  final bool? legacyEngine;
  final double? solveSeconds;
  final String? message;

  bool get active => status == 'QUEUED' || status == 'RUNNING';
  bool get succeeded => status == 'SUCCEEDED';
  bool get failed => status == 'FAILED';

  factory CalendarGenerationJob.fromJson(Map<String, dynamic> json) {
    return CalendarGenerationJob(
      id: json['id'] as String,
      seasonId: json['seasonId'] as String,
      status: json['status'] as String,
      seen: json['seen'] == true,
      rounds: (json['rounds'] as num?)?.toInt(),
      placed: (json['placed'] as num?)?.toInt(),
      pending: (json['pending'] as num?)?.toInt(),
      outsidePreferences: (json['outsidePreferences'] as num?)?.toInt(),
      optimal: json['optimal'] as bool?,
      legacyEngine: json['legacyEngine'] as bool?,
      solveSeconds: (json['solveSeconds'] as num?)?.toDouble(),
      message: json['message'] as String?,
    );
  }
}

class CalendarGenerationApi {
  CalendarGenerationApi(this.dio);

  final Dio dio;

  static const String _base = '/v1/planning';

  String _season(String seasonId) => '$_base/seasons/${Uri.encodeComponent(seasonId)}';

  /// Starts the generation and answers at once; the work continues on the server.
  Future<CalendarGenerationJob> start(String seasonId, {bool replaceDrafts = false}) async {
    final response = await dio.post<Map<String, dynamic>>(
      '${_season(seasonId)}/generate',
      queryParameters: {'replaceDrafts': replaceDrafts},
    );
    return CalendarGenerationJob.fromJson(response.data!);
  }

  Future<CalendarGenerationJob?> latest(String seasonId) async {
    final response = await dio.get<dynamic>('${_season(seasonId)}/generation-jobs/latest');
    final data = response.data;
    if (data is! Map) {
      return null;
    }
    return CalendarGenerationJob.fromJson(Map<String, dynamic>.from(data));
  }

  /// Finished generations requested by the current user that were not acknowledged yet.
  Future<List<CalendarGenerationJob>> unseen() async {
    final response = await dio.get<List<dynamic>>('$_base/generation-jobs/unseen');
    return (response.data ?? const <dynamic>[])
        .map((item) => CalendarGenerationJob.fromJson(Map<String, dynamic>.from(item as Map)))
        .toList(growable: false);
  }

  Future<void> markSeen(String jobId) async {
    await dio.post<void>('$_base/generation-jobs/${Uri.encodeComponent(jobId)}/seen');
  }
}
