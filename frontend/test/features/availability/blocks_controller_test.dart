import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../lib/features/availability/data/availability_api.dart';
import '../../../lib/features/availability/domain/availability_block.dart';
import '../../../lib/features/availability/presentation/block_draft.dart';
import '../../../lib/features/availability/presentation/blocks_controller.dart';

AvailabilityBlock _block(
  String id, {
  BlockScope scope = BlockScope.team,
  String reference = 't1',
  String status = 'BLOCKED',
  bool active = true,
  DateTime? start,
}) {
  final from = start ?? DateTime.utc(2027, 3, 10);

  return AvailabilityBlock(
    id: id,
    scope: scope,
    referenceId: reference,
    startAt: from,
    endAt: from.add(const Duration(days: 1)),
    status: status,
    active: active,
  );
}

class _FakeApi extends AvailabilityApi {
  _FakeApi(this.blocks) : super(Dio());

  final List<AvailabilityBlock> blocks;
  final List<String> deactivated = [];
  int lists = 0;
  Object? failure;

  @override
  Future<List<AvailabilityBlock>> list({BlockScope? scope, String? referenceId}) async {
    lists++;
    return blocks;
  }

  @override
  Future<AvailabilityBlock> deactivate(String id) async {
    final problem = failure;
    if (problem != null) {
      throw problem;
    }
    deactivated.add(id);
    return blocks.firstWhere((block) => block.id == id);
  }
}

BlocksController _controller(_FakeApi api) {
  final controller = BlocksController(
    api: api,
    teamNames: () async => {'t1': 'Norte', 't2': 'Sur'},
    venueNames: () async => {'v1': 'Polideportivo'},
  );
  addTearDown(controller.dispose);
  return controller;
}

void main() {
  test('it lists only blocks, active first and then by date, with names', () async {
    final api = _FakeApi([
      _block('later', start: DateTime.utc(2027, 3, 12)),
      _block('sooner', start: DateTime.utc(2027, 3, 10), scope: BlockScope.venue, reference: 'v1'),
      _block('removed', start: DateTime.utc(2027, 3, 1), active: false),
      _block('other-status', status: 'AVAILABLE'),
    ]);
    final controller = _controller(api);

    await controller.load();

    expect(controller.state.rows.map((row) => row.block.id), ['sooner', 'later', 'removed']);
    expect(controller.state.rows.first.name, 'Polideportivo');
    expect(controller.state.rows[1].name, 'Norte');
  });

  test('removed blocks are hidden until the user asks for them', () async {
    final api = _FakeApi([_block('b1'), _block('b2', active: false)]);
    final controller = _controller(api);
    await controller.load();

    expect(controller.state.visible().map((row) => row.block.id), ['b1']);

    controller.setShowRemoved(true);
    expect(controller.state.visible().map((row) => row.block.id), ['b1', 'b2']);
  });

  test('the filters pick a kind or one single element', () async {
    final api = _FakeApi([
      _block('team-1'),
      _block('team-2', reference: 't2'),
      _block('venue-1', scope: BlockScope.venue, reference: 'v1'),
    ]);
    final controller = _controller(api);
    await controller.load();

    controller.setScope(BlockScope.venue);
    expect(controller.state.visible().map((row) => row.block.id), ['venue-1']);

    controller.setScope(null);
    final single = controller.state.visible(focusScope: BlockScope.team, focusReference: 't2');
    expect(single.map((row) => row.block.id), ['team-2']);
  });

  test('the form can choose among the teams and venues, sorted by name', () async {
    final controller = _controller(_FakeApi([]));
    await controller.load();

    expect(controller.state.optionsFor(BlockScope.team).map((o) => o.name), ['Norte', 'Sur']);
    expect(controller.state.optionsFor(BlockScope.venue).single.id, 'v1');
  });

  test('removing a block calls the API and reloads the list', () async {
    final api = _FakeApi([_block('b1')]);
    final controller = _controller(api);
    await controller.load();

    final error = await controller.setActive(api.blocks.first, false);

    expect(error, isNull);
    expect(api.deactivated, ['b1']);
    expect(api.lists, 2);
  });

  test('a failed write returns the message and does not reload', () async {
    final api = _FakeApi([_block('b1')]);
    api.failure = DioException(
      requestOptions: RequestOptions(path: '/v1/availability/b1/deactivate'),
      response: Response(
        requestOptions: RequestOptions(path: '/v1/availability/b1/deactivate'),
        statusCode: 403,
      ),
      type: DioExceptionType.badResponse,
    );
    final controller = _controller(api);
    await controller.load();

    final error = await controller.setActive(api.blocks.first, false);

    expect(error, 'No tienes permisos para esta operación.');
    expect(api.lists, 1);
  });

  test('saving an invalid draft is rejected before calling the API', () async {
    final api = _FakeApi([]);
    final controller = _controller(api);

    final error = await controller.save(draft: BlockDraft());

    expect(error, 'Elige el equipo.');
    expect(api.lists, 0);
  });
}
