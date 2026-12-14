import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../data/data_import_api.dart';
import '../domain/import_models.dart';
import 'import_controller.dart';

final dataImportApiProvider = Provider<DataImportApi>((ref) {
  return DioDataImportApi(ref.watch(dioProvider));
});

final importControllerProvider = StateNotifierProvider.autoDispose<ImportController, ImportState>((ref) {
  return ImportController(ref.watch(dataImportApiProvider));
});
