import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../domain/field_week_cells.dart';

final fieldWeekCellsApiProvider = Provider<FieldWeekCellsApi>((ref) {
  return FieldWeekCellsApi(ref.watch(dioProvider));
});

/// Day-by-hour opening of the fields in a season week.
class FieldWeekCellsApi {
  FieldWeekCellsApi(this.dio);

  final Dio dio;

  static const String _path = '/v1/fields/availability/cells';

  /// Every field enabled in the week with the cells it offers.
  Future<List<FieldWeekCells>> week(String seasonId, int week) async {
    final response = await dio.get<Map<String, dynamic>>(
      _path,
      queryParameters: {'seasonId': seasonId, 'weekNumber': week},
    );
    final rows = response.data?['fields'] as List? ?? const [];
    return [for (final row in rows) FieldWeekCells.fromJson(row as Map<String, dynamic>)];
  }

  /// Saves the cells one field offers in the week.
  Future<FieldWeekCells> save(String seasonId, int week, String fieldId, Set<String> openCells) async {
    final keys = openCells.toList()..sort();
    final response = await dio.put<Map<String, dynamic>>(
      _path,
      data: {
        'seasonId': seasonId,
        'weekNumber': week,
        'fieldId': fieldId,
        'openCells': [
          for (final key in keys) {'day': dayOfKey(key), 'hour': hourOfKey(key)},
        ],
      },
    );
    return FieldWeekCells.fromJson(response.data!);
  }

  /// Returns one field, or every field when [fieldId] is null, to its general opening for the week.
  Future<void> reset(String seasonId, int week, {String? fieldId}) async {
    await dio.delete<void>(
      _path,
      queryParameters: {
        'seasonId': seasonId,
        'weekNumber': week,
        if (fieldId != null) 'fieldId': fieldId,
      },
    );
  }

  /// Copies the cells of [sourceWeek] to [targetWeeks]. Without [fieldIds], every field of the source week.
  Future<int> copyWeek(String seasonId, int sourceWeek, List<int> targetWeeks, {List<String>? fieldIds}) async {
    final response = await dio.post<Map<String, dynamic>>(
      '$_path/copy-week',
      data: {
        'seasonId': seasonId,
        'sourceWeek': sourceWeek,
        'targetWeeks': targetWeeks,
        if (fieldIds != null && fieldIds.isNotEmpty) 'fieldIds': fieldIds,
      },
    );
    return (response.data?['weeksUpdated'] as num?)?.toInt() ?? targetWeeks.length;
  }

  /// Gives the fields in [toFieldIds] the cells [fromFieldId] offers in the week.
  Future<void> applyField(String seasonId, int week, String fromFieldId, List<String> toFieldIds) async {
    await dio.post<dynamic>(
      '$_path/apply-field',
      data: {
        'seasonId': seasonId,
        'weekNumber': week,
        'fromFieldId': fromFieldId,
        'toFieldIds': toFieldIds,
      },
    );
  }
}
