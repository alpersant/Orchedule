import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../lib/features/availability/data/availability_api.dart';
import '../../../lib/features/availability/domain/affected_game.dart';
import '../../../lib/features/availability/domain/availability_block.dart';
import '../../../lib/features/availability/presentation/affected_games_dialog.dart';

class _Adapter implements HttpClientAdapter {
  _Adapter(this.body);

  final String body;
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
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

const _game = '{"gameId":"g1","home":"Norte","away":"Sur","at":"2027-03-10T17:00:00Z",'
    '"roundNumber":4,"status":"DRAFT","seasonId":"s1","seasonName":"Liga 2027",'
    '"field":"Campo A","venue":"Polideportivo"}';

void main() {
  test('a game is read with its date in UTC', () {
    final game = AffectedGame.fromJson({
      'gameId': 'g1',
      'home': 'Norte',
      'away': 'Sur',
      'at': '2027-03-10T17:00:00Z',
      'roundNumber': null,
      'status': 'LEGACY',
    });

    expect(game.at, DateTime.utc(2027, 3, 10, 17));
    expect(game.roundNumber, isNull);
    expect(game.statusLabel, 'Planificación anterior');
  });

  test('the impact request sends the element and the period in UTC', () async {
    final adapter = _Adapter('[$_game]');
    final dio = Dio(BaseOptions(baseUrl: 'http://test/api'))..httpClientAdapter = adapter;

    final games = await AvailabilityApi(dio).impact(
      scope: BlockScope.venue,
      referenceId: 'v1',
      startAt: DateTime.utc(2027, 3, 9, 23),
      endAt: DateTime.utc(2027, 3, 10, 23),
    );

    expect(games.single.home, 'Norte');
    expect(adapter.last!.path, '/v1/availability/impact');
    expect(adapter.last!.queryParameters, {
      'scope': 'VENUE',
      'referenceId': 'v1',
      'startAt': '2027-03-09T23:00:00.000Z',
      'endAt': '2027-03-10T23:00:00.000Z',
    });
  });

  test('the dialog lines describe the game', () {
    final game = AffectedGame(
      gameId: 'g1',
      home: 'Norte',
      away: 'Sur',
      at: DateTime(2027, 3, 10, 18).toUtc(),
      status: 'DRAFT',
      roundNumber: 4,
      seasonName: 'Liga 2027',
      field: 'Campo A',
      venue: 'Polideportivo',
    );

    expect(affectedGameLine(game), 'Norte – Sur');
    expect(
      affectedGameDetail(game),
      '10/03/2027 18:00 · Polideportivo · Campo A · Jornada 4 (borrador) · Liga 2027',
    );
  });

  test('a game of the earlier planner has no round and may have no field', () {
    final game = AffectedGame(
      gameId: 'g2',
      home: 'Este',
      away: 'Oeste',
      at: DateTime(2027, 3, 10, 20).toUtc(),
      status: 'LEGACY',
      venue: 'Polideportivo',
    );

    expect(affectedGameDetail(game), '10/03/2027 20:00 · Polideportivo · Planificación anterior');
  });
}
