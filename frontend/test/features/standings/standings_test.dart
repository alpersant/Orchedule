import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orchedule_app/features/standings/data/standings_api.dart';
import 'package:orchedule_app/features/standings/domain/standings.dart';
import 'package:orchedule_app/features/standings/presentation/standings_page.dart';

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.status, this.body);

  final int status;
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
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

const _sample = """
{
  "profileName": "Fútbol",
  "scoreLabel": "Goles",
  "drawsAllowed": true,
  "gamesTotal": 3,
  "gamesWithResult": 2,
  "rows": [
    {"teamId": "a", "teamName": "Equipo A", "rank": 1, "played": 1, "won": 1,
     "drawn": 0, "lost": 0, "scoreFor": 2, "scoreAgainst": 0,
     "scoreDifference": 2, "points": 3, "tied": false},
    {"teamId": "c", "teamName": "Equipo C", "rank": 2, "played": 1, "won": 0,
     "drawn": 1, "lost": 0, "scoreFor": 1, "scoreAgainst": 1,
     "scoreDifference": 0, "points": 1, "tied": true},
    {"teamId": "b", "teamName": "Equipo B", "rank": 2, "played": 2, "won": 0,
     "drawn": 1, "lost": 1, "scoreFor": 1, "scoreAgainst": 3,
     "scoreDifference": -2, "points": 1, "tied": true}
  ]
}
""";

Standings _standings({int withResult = 2, int total = 3}) {
  return Standings.fromJson({
    'profileName': 'Fútbol',
    'scoreLabel': 'Goles',
    'drawsAllowed': true,
    'gamesTotal': total,
    'gamesWithResult': withResult,
    'rows': [
      {
        'teamId': 'a', 'teamName': 'Equipo A', 'rank': 1, 'played': 1,
        'won': 1, 'drawn': 0, 'lost': 0, 'scoreFor': 2, 'scoreAgainst': 0,
        'scoreDifference': 2, 'points': 3, 'tied': false,
      },
      {
        'teamId': 'b', 'teamName': 'Equipo B', 'rank': 2, 'played': 1,
        'won': 0, 'drawn': 1, 'lost': 0, 'scoreFor': 1, 'scoreAgainst': 1,
        'scoreDifference': 0, 'points': 1, 'tied': true,
      },
      {
        'teamId': 'c', 'teamName': 'Equipo C', 'rank': 2, 'played': 1,
        'won': 0, 'drawn': 1, 'lost': 0, 'scoreFor': 1, 'scoreAgainst': 1,
        'scoreDifference': 0, 'points': 1, 'tied': true,
      },
    ],
  });
}

Future<void> _pump(
  WidgetTester tester,
  Future<Standings> Function() load,
) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        standingsProvider.overrideWith((ref, id) => load()),
      ],
      child: const MaterialApp(home: StandingsPage(seasonId: 's1')),
    ),
  );
  await tester.pumpAndSettle();
}

DioException _failure(int? status, [Object? data]) => DioException(
      requestOptions: RequestOptions(path: 'x'),
      response: status == null
          ? null
          : Response(
              requestOptions: RequestOptions(path: 'x'),
              statusCode: status,
              data: data,
            ),
    );

void main() {
  group('Standings model', () {
    test('reads the table the server sends', () {
      final data = _standings();

      expect(data.profileName, 'Fútbol');
      expect(data.gamesWithResult, 2);
      expect(data.hasResults, isTrue);
      expect(data.hasTies, isTrue);
      expect(data.rows.first.teamName, 'Equipo A');
      expect(data.rows.first.points, 3);
      expect(data.rows.first.scoreDifference, 2);
    });

    test('is tolerant with missing optional fields', () {
      final data = Standings.fromJson({
        'rows': [
          {'teamName': 'Solo nombre', 'scoreFor': 5, 'scoreAgainst': 2},
        ],
      });

      expect(data.scoreLabel, 'Marcador');
      expect(data.hasResults, isFalse);
      expect(data.rows.single.scoreDifference, 3);
      expect(data.rows.single.tied, isFalse);
    });
  });

  group('StandingsApi', () {
    test('calls the standings endpoint of the season', () async {
      final adapter = _FakeAdapter(200, _sample);
      final dio = Dio(BaseOptions(baseUrl: 'http://localhost/api'))
        ..httpClientAdapter = adapter;

      final data = await StandingsApi(dio).standings('abc');

      expect(adapter.last!.uri.path, '/api/v1/seasons/abc/standings');
      expect(data.rows.map((row) => row.teamName),
          ['Equipo A', 'Equipo C', 'Equipo B']);
      expect(data.rows.last.scoreDifference, -2);
    });

    test('shows the message of the server when it sends one', () async {
      final adapter =
          _FakeAdapter(404, '{"message":"La temporada no existe."}');
      final dio = Dio(BaseOptions(baseUrl: 'http://localhost/api'))
        ..httpClientAdapter = adapter;

      Object? error;
      try {
        await StandingsApi(dio).standings('nope');
      } catch (e) {
        error = e;
      }

      expect(StandingsApi.message(error!), 'La temporada no existe.');
    });

    test('has a clear message for each common failure', () {
      expect(StandingsApi.message(_failure(401)), contains('sesión'));
      expect(StandingsApi.message(_failure(403)), contains('permiso'));
      expect(StandingsApi.message(_failure(null)), contains('contactar'));
    });
  });

  group('StandingsPage', () {
    testWidgets('shows the table with points, difference and ties',
        (tester) async {
      await _pump(tester, () async => _standings());

      expect(find.text('Clasificación'), findsOneWidget);
      expect(find.text('Fútbol'), findsOneWidget);
      expect(find.text('2 de 3 partidos con resultado'), findsOneWidget);
      expect(find.text('Equipo A'), findsOneWidget);
      expect(find.text('+2'), findsOneWidget);
      expect(find.text('2='), findsNWidgets(2));
      expect(find.textContaining('comparten puesto'), findsOneWidget);
      expect(find.text('E'), findsOneWidget);
    });

    testWidgets('hides the draws column when the sport has no draws',
        (tester) async {
      final data = Standings.fromJson({
        'profileName': 'Raqueta',
        'scoreLabel': 'Sets',
        'drawsAllowed': false,
        'gamesTotal': 1,
        'gamesWithResult': 1,
        'rows': [
          {
            'teamName': 'Equipo A', 'rank': 1, 'played': 1, 'won': 1,
            'lost': 0, 'scoreFor': 2, 'scoreAgainst': 0, 'points': 3,
          },
        ],
      });

      await _pump(tester, () async => data);

      expect(find.text('E'), findsNothing);
      expect(find.text('Pts'), findsOneWidget);
    });

    testWidgets('explains that there are no results yet', (tester) async {
      await _pump(tester, () async => _standings(withResult: 0));

      expect(find.text('Aún no hay resultados'), findsOneWidget);
      expect(find.byType(DataTable), findsNothing);
    });

    testWidgets('shows the server message and can retry', (tester) async {
      var calls = 0;
      await _pump(tester, () async {
        calls++;
        if (calls == 1) {
          throw _failure(404, {'message': 'La temporada no existe.'});
        }
        return _standings();
      });

      expect(find.text('La temporada no existe.'), findsOneWidget);

      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();

      expect(find.text('Equipo A'), findsOneWidget);
      expect(calls, 2);
    });
  });
}
