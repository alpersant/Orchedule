import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orchedule_app/features/data_import/data/data_import_api.dart';
import 'package:orchedule_app/features/data_import/domain/import_kind.dart';
import 'package:orchedule_app/features/data_import/domain/import_models.dart';
import 'package:orchedule_app/features/data_import/presentation/import_controller.dart';

class _FakeApi implements DataImportApi {
  int previewCalls = 0;
  int confirmCalls = 0;
  bool previewValid = true;
  Object? confirmError;
  List<ImportTarget> targetList = const [
    ImportTarget(id: '11111111-1111-1111-1111-111111111111', name: 'Sede'),
  ];

  @override
  Future<List<ImportTarget>> targets(ImportKind kind) async => targetList;

  @override
  Future<ImportPreview> preview({
    required ImportKind kind,
    String? targetId,
    required String csv,
    bool replaceExisting = false,
  }) async {
    previewCalls++;
    return ImportPreview(
      sha256: 'hash',
      count: 1,
      valid: previewValid,
      rows: [
        ImportRow(line: 2, label: 'Norte', errors: previewValid ? const [] : const ['Error']),
      ],
    );
  }

  @override
  Future<ImportResult> confirm({
    required ImportKind kind,
    String? targetId,
    required String csv,
    required String sha256,
    bool replaceExisting = false,
  }) async {
    confirmCalls++;
    if (confirmError != null) {
      throw confirmError!;
    }
    return const ImportResult(created: 1);
  }
}

Future<bool> _load(ImportController controller, String text) {
  final bytes = Uint8List.fromList(utf8.encode(text));
  return controller.loadFile(name: 'a.csv', size: bytes.length, read: () async => bytes);
}

void main() {
  late _FakeApi api;
  late ImportController controller;

  setUp(() {
    api = _FakeApi();
    controller = ImportController(api);
  });

  tearDown(() => controller.dispose());

  test('confirm is ignored without a valid preview', () async {
    await _load(controller, 'name\nNorte\n');
    expect(await controller.confirm(), isFalse);

    api.previewValid = false;
    await controller.preview();
    expect(await controller.confirm(), isFalse);
    expect(api.confirmCalls, 0);
  });

  test('preview then confirm completes the import and clears the file', () async {
    await _load(controller, 'name\nNorte\n');
    expect(await controller.preview(), isTrue);
    expect(controller.state.preview!.valid, isTrue);

    expect(await controller.confirm(), isTrue);
    expect(controller.state.result!.created, 1);
    expect(controller.state.preview, isNull);
    expect(controller.state.content, isNull);
    expect(api.confirmCalls, 1);
  });

  test('changing the file, the replace switch or the target invalidates the preview', () async {
    await controller.selectKind(ImportKind.preferences);
    controller.setTarget('11111111-1111-1111-1111-111111111111');
    await _load(controller, 'team\nA\n');
    await controller.preview();
    expect(controller.state.preview, isNotNull);

    controller.setReplaceExisting(true);
    expect(controller.state.preview, isNull);

    await controller.preview();
    await _load(controller, 'team\nB\n');
    expect(controller.state.preview, isNull);

    await controller.preview();
    controller.setTarget(null);
    expect(controller.state.preview, isNull);
  });

  test('a kind with a parent requires a target before previewing', () async {
    await controller.selectKind(ImportKind.fields);
    expect(controller.state.targets, hasLength(1));
    await _load(controller, 'name\nCampo\n');
    expect(controller.state.canPreview, isFalse);
    expect(await controller.preview(), isFalse);
    expect(api.previewCalls, 0);

    controller.setTarget('11111111-1111-1111-1111-111111111111');
    expect(controller.state.canPreview, isTrue);
  });

  test('rejects empty, oversized and non UTF-8 files with Spanish messages', () async {
    expect(await controller.loadFile(name: 'a.csv', size: 0, read: () async => Uint8List(0)), isFalse);
    expect(controller.state.error, 'El archivo está vacío.');

    var read = false;
    expect(
      await controller.loadFile(
        name: 'big.csv',
        size: ImportKind.maxFileBytes + 1,
        read: () async {
          read = true;
          return Uint8List(0);
        },
      ),
      isFalse,
    );
    expect(read, isFalse);
    expect(controller.state.error, 'El archivo supera el tamaño máximo de 128 KiB.');

    final invalid = Uint8List.fromList([0xff, 0xfe, 0x41]);
    expect(await controller.loadFile(name: 'x.csv', size: 3, read: () async => invalid), isFalse);
    expect(controller.state.error, 'El archivo debe estar codificado en UTF-8.');
  });

  test('a failed confirmation shows the server message and requires a new review', () async {
    await _load(controller, 'name\nNorte\n');
    await controller.preview();
    final request = RequestOptions(path: '/x');
    api.confirmError = DioException(
      requestOptions: request,
      response: Response<Map<String, dynamic>>(
        requestOptions: request,
        statusCode: 400,
        data: {'message': 'El equipo ya existe'},
      ),
    );

    expect(await controller.confirm(), isFalse);
    expect(controller.state.error, 'El equipo ya existe');
    expect(controller.state.preview, isNull);
    expect(controller.state.busy, isFalse);
  });

  test('maps permission and connection errors', () async {
    await _load(controller, 'name\nNorte\n');
    await controller.preview();
    final request = RequestOptions(path: '/x');

    api.confirmError = DioException(
      requestOptions: request,
      response: Response<dynamic>(requestOptions: request, statusCode: 403),
    );
    await controller.confirm();
    expect(controller.state.error, 'No tienes permisos para esta operación.');

    await controller.preview();
    api.confirmError = DioException(requestOptions: request, type: DioExceptionType.connectionError);
    await controller.confirm();
    expect(controller.state.error, 'No se ha podido conectar con el servidor. Inténtalo de nuevo.');
  });
}
