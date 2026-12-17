import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orchedule_app/features/season_rules/domain/season_rules.dart';
import 'package:orchedule_app/features/season_rules/presentation/season_rules_controller.dart';

DioException failure(int? status, [Object? body]) {
  final request = RequestOptions(path: '/x');
  return DioException(
    requestOptions: request,
    response: status == null
        ? null
        : Response<dynamic>(requestOptions: request, statusCode: status, data: body),
  );
}

void main() {
  group('field validation', () {
    test('accepts the limits of each range', () {
      expect(validateRestHours('0'), isNull);
      expect(validateRestHours('$kMaxRestHours'), isNull);
      expect(validateMatchesPerWeek('1'), isNull);
      expect(validateMatchesPerWeek('$kMaxMatchesPerWeek'), isNull);
    });

    test('rejects empty, non-numeric, and out-of-range values', () {
      expect(validateRestHours(''), isNotNull);
      expect(validateRestHours(null), isNotNull);
      expect(validateRestHours('abc'), isNotNull);
      expect(validateRestHours('${kMaxRestHours + 1}'), isNotNull);
      expect(validateMatchesPerWeek('0'), isNotNull);
      expect(validateMatchesPerWeek('${kMaxMatchesPerWeek + 1}'), isNotNull);
    });
  });

  test('a rule is described in one readable line', () {
    expect(describeRule(48, 2), 'Descanso 48 h · máx. 2 por semana');
  });

  test('the overview is parsed from the API response', () {
    final overview = RulesOverview.fromJson({
      'seasonId': 's1',
      'defaultMinRestHours': 48,
      'defaultMaxMatchesPerWeek': 2,
      'canManage': true,
      'teams': [
        {
          'teamId': 't1',
          'teamName': 'Norte',
          'minRestHours': 24,
          'maxMatchesPerWeek': 1,
          'overridden': true,
        },
        {
          'teamId': 't2',
          'teamName': 'Sur',
          'minRestHours': 48,
          'maxMatchesPerWeek': 2,
          'overridden': false,
        },
      ],
    });

    expect(overview.canManage, isTrue);
    expect(overview.teams, hasLength(2));
    expect(overview.exceptions, 1);
  });

  group('error messages', () {
    test('prefers the first field error sent by the server', () {
      final message = SeasonRulesController.describeError(failure(400, {
        'errors': [
          {'field': 'minRestHours', 'message': 'El descanso mínimo debe estar entre 0 y 336 horas.'},
        ],
      }));

      expect(message, 'El descanso mínimo debe estar entre 0 y 336 horas.');
    });

    test('uses the problem detail when there are no field errors', () {
      expect(
        SeasonRulesController.describeError(failure(404, {'detail': 'La temporada todavía no tiene calendario.'})),
        'La temporada todavía no tiene calendario.',
      );
    });

    test('explains missing permissions and lost connections', () {
      expect(SeasonRulesController.describeError(failure(403)),
          'No tienes permisos para cambiar las reglas.');
      expect(SeasonRulesController.describeError(failure(null)),
          'No se pudo contactar con el servidor.');
    });
  });
}
