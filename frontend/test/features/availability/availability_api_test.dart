import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../lib/features/availability/data/availability_api.dart';
import '../../../lib/features/availability/domain/availability_block.dart';

class _Adapter implements HttpClientAdapter {
  _Adapter(this.body, {this.status = 200});

  final String body;
  final int status;
  RequestOptions? last;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    last = options;
    return ResponseBody.fromString(
      body,
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

const _rule = '{"id":"b1","scope":"VENUE","referenceId":"v1",'
    '"startAt":"2027-03-10T00:00:00+01:00","endAt":"2027-03-11T00:00:00+01:00",'
    '"status":"BLOCKED","reason":"Obras","active":true}';

(AvailabilityApi, _Adapter) _api(String body, {int status = 200}) {
  final adapter = _Adapter(body, status: status);
  final dio = Dio(BaseOptions(baseUrl: 'http://test/api'))..httpClientAdapter = adapter;
  return (AvailabilityApi(dio), adapter);
}

void main() {
  test('a rule is read with its instants in UTC', () {
    final block = AvailabilityBlock.fromJson({
      'id': 'b1',
      'scope': 'TEAM',
      'referenceId': 't1',
      'startAt': '2027-03-10T00:00:00+01:00',
      'endAt': '2027-03-11T00:00:00+01:00',
      'status': 'BLOCKED',
      'reason': '  ',
      'active': true,
    });

    expect(block.scope, BlockScope.team);
    expect(block.startAt, DateTime.utc(2027, 3, 9, 23));
    expect(block.endAt, DateTime.utc(2027, 3, 10, 23));
    expect(block.isBlock, isTrue);
    expect(block.reason, isNull);
  });

  test('an unknown scope is rejected', () {
    expect(
      () => AvailabilityBlock.fromJson({
        'id': 'b1',
        'scope': 'FIELD',
        'referenceId': 'f1',
        'startAt': '2027-03-10T00:00:00Z',
        'endAt': '2027-03-11T00:00:00Z',
        'status': 'BLOCKED',
        'active': true,
      }),
      throwsFormatException,
    );
  });

  test('the request body is always a block with UTC instants', () {
    final body = AvailabilityBlock.body(
      scope: BlockScope.venue,
      referenceId: 'v1',
      startAt: DateTime.utc(2027, 3, 9, 23),
      endAt: DateTime.utc(2027, 3, 10, 23),
      reason: '  Obras  ',
    );

    expect(body['scope'], 'VENUE');
    expect(body['status'], 'BLOCKED');
    expect(body['startAt'], '2027-03-09T23:00:00.000Z');
    expect(body['reason'], 'Obras');
    expect(body.containsKey('active'), isFalse);
  });

  test('listing without a filter sends no query', () async {
    final (api, adapter) = _api('[$_rule]');

    final rules = await api.list();

    expect(rules.single.id, 'b1');
    expect(adapter.last!.path, '/v1/availability');
    expect(adapter.last!.queryParameters, isEmpty);
  });

  test('listing one venue sends scope and reference', () async {
    final (api, adapter) = _api('[$_rule]');

    await api.list(scope: BlockScope.venue, referenceId: 'v1');

    expect(adapter.last!.queryParameters, {'scope': 'VENUE', 'referenceId': 'v1'});
  });

  test('creating posts the block and returns the saved rule', () async {
    final (api, adapter) = _api(_rule, status: 201);

    final saved = await api.create(
      scope: BlockScope.venue,
      referenceId: 'v1',
      startAt: DateTime.utc(2027, 3, 9, 23),
      endAt: DateTime.utc(2027, 3, 10, 23),
      reason: 'Obras',
    );

    expect(adapter.last!.method, 'POST');
    expect((adapter.last!.data as Map)['status'], 'BLOCKED');
    expect(saved.reason, 'Obras');
  });

  test('deactivating and reactivating use their own routes', () async {
    final (api, adapter) = _api(_rule);

    await api.deactivate('b1');
    expect(adapter.last!.method, 'PATCH');
    expect(adapter.last!.path, '/v1/availability/b1/deactivate');

    await api.activate('b1');
    expect(adapter.last!.path, '/v1/availability/b1/activate');
  });

  test('the known server messages are shown in Spanish', () async {
    final (api, _) = _api(
      '{"message":"An overlapping availability rule already exists for this scope and reference"}',
      status: 422,
    );

    try {
      await api.deactivate('b1');
      fail('it should have failed');
    } on DioException catch (error) {
      expect(AvailabilityApi.message(error), 'Ya hay un bloqueo activo que se solapa con esas fechas.');
    }
  });
}
