import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/data_import_api.dart';
import '../domain/import_kind.dart';
import '../domain/import_models.dart';

class ImportController extends StateNotifier<ImportState> {
  ImportController(this._api) : super(const ImportState());

  final DataImportApi _api;
  bool _alive = true;
  int _targetsRequest = 0;

  /// Switches the kind of import and resets everything that depended on the previous one.
  Future<void> selectKind(ImportKind kind) async {
    if (state.busy) {
      return;
    }
    state = ImportState(kind: kind);
    if (!kind.needsTarget) {
      return;
    }
    final token = ++_targetsRequest;
    state = state.copyWith(targetsLoading: true);
    try {
      final targets = await _api.targets(kind);
      if (_alive && token == _targetsRequest) {
        state = state.copyWith(targets: targets, targetsLoading: false);
      }
    } catch (error) {
      if (_alive && token == _targetsRequest) {
        state = state.copyWith(targetsLoading: false, error: _message(error));
      }
    }
  }

  void setTarget(String? id) {
    if (state.busy) {
      return;
    }
    state = state.copyWith(
      targetId: id,
      clearTarget: id == null,
      clearPreview: true,
      clearResult: true,
      clearError: true,
    );
  }

  void setReplaceExisting(bool value) {
    if (state.busy) {
      return;
    }
    state = state.copyWith(replaceExisting: value, clearPreview: true, clearError: true);
  }

  /// Validates size and encoding before accepting a file; returns whether it was accepted.
  Future<bool> loadFile({
    required String name,
    required int size,
    required ReadFileBytes read,
  }) async {
    if (state.busy) {
      return false;
    }
    if (size <= 0) {
      state = state.copyWith(clearFile: true, clearPreview: true, error: 'El archivo está vacío.');
      return false;
    }
    if (size > ImportKind.maxFileBytes) {
      state = state.copyWith(
        clearFile: true,
        clearPreview: true,
        error: 'El archivo supera el tamaño máximo de 128 KiB.',
      );
      return false;
    }
    try {
      final bytes = await read();
      // Strict decoding: malformed UTF-8 is reported instead of silently replaced.
      final text = utf8.decode(bytes);
      if (!_alive) {
        return false;
      }
      state = state.copyWith(
        fileName: name,
        fileSize: bytes.length,
        content: text,
        clearPreview: true,
        clearResult: true,
        clearError: true,
      );
      return true;
    } on FormatException {
      if (_alive) {
        state = state.copyWith(
          clearFile: true,
          clearPreview: true,
          error: 'El archivo debe estar codificado en UTF-8.',
        );
      }
      return false;
    } catch (_) {
      if (_alive) {
        state = state.copyWith(
          clearFile: true,
          clearPreview: true,
          error: 'No se ha podido leer el archivo seleccionado.',
        );
      }
      return false;
    }
  }

  Future<bool> preview() async {
    if (!state.canPreview) {
      return false;
    }
    final snapshot = state;
    state = state.copyWith(busy: true, clearError: true, clearPreview: true);
    try {
      final preview = await _api.preview(
        kind: snapshot.kind,
        targetId: snapshot.targetId,
        csv: snapshot.content!,
        replaceExisting: snapshot.replaceExisting,
      );
      if (_alive) {
        state = state.copyWith(busy: false, preview: preview);
      }
      return true;
    } catch (error) {
      if (_alive) {
        state = state.copyWith(busy: false, error: _message(error));
      }
      return false;
    }
  }

  /// Confirms the previewed file; ignored unless the preview is valid and still current.
  Future<bool> confirm() async {
    final snapshot = state;
    final preview = snapshot.preview;
    if (!snapshot.canConfirm || preview == null) {
      return false;
    }
    state = state.copyWith(busy: true, clearError: true);
    try {
      final result = await _api.confirm(
        kind: snapshot.kind,
        targetId: snapshot.targetId,
        csv: snapshot.content!,
        sha256: preview.sha256,
        replaceExisting: snapshot.replaceExisting,
      );
      if (_alive) {
        state = state.copyWith(busy: false, result: result, clearPreview: true, clearFile: true);
      }
      return true;
    } catch (error) {
      // The server state may have changed, so the preview must be reviewed again.
      if (_alive) {
        state = state.copyWith(busy: false, clearPreview: true, error: _message(error));
      }
      return false;
    }
  }

  /// Starts a new import of the same kind.
  Future<void> reset() => selectKind(state.kind);

  String _message(Object error) {
    if (error is DioException) {
      final body = error.response?.data;
      if (body is Map && body['message'] is String) {
        return body['message'] as String;
      }
      final status = error.response?.statusCode;
      if (status == 401 || status == 403) {
        return 'No tienes permisos para esta operación.';
      }
      if (status == 409) {
        return 'Los datos han cambiado mientras se importaban. Revisa el archivo de nuevo.';
      }
      if (error.response == null) {
        return 'No se ha podido conectar con el servidor. Inténtalo de nuevo.';
      }
    }
    return 'No se pudo completar la operación. Inténtalo de nuevo.';
  }

  @override
  void dispose() {
    _alive = false;
    ++_targetsRequest;
    super.dispose();
  }
}
