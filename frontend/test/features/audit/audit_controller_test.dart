import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orchedule_app/features/audit/domain/audit_report.dart';
import 'package:orchedule_app/features/audit/presentation/audit_controller.dart';

import 'audit_test_data.dart';

void main() {
  const query = (seasonId: seasonA, includeDraft: false);

  test('carga el informe y deja el estado sin error', () async {
    final repository = FakeAuditRepository((id, draft) async => sampleReport());
    final controller = AuditController(repository, query);

    await controller.load();

    expect(controller.state.loading, isFalse);
    expect(controller.state.error, isNull);
    expect(controller.state.report?.evaluatedGames, 8);
    expect(repository.calls.single, (seasonId: seasonA, includeDraft: false));
    controller.dispose();
  });

  test('un fallo conserva el último informe y muestra un mensaje seguro', () async {
    var fail = false;
    final repository = FakeAuditRepository((id, draft) async {
      if (fail) {
        final options = RequestOptions(path: '/x');
        throw DioException(
          requestOptions: options,
          response: Response<dynamic>(requestOptions: options, statusCode: 403),
        );
      }
      return sampleReport();
    });
    final controller = AuditController(repository, query);

    await controller.load();
    fail = true;
    await controller.load();

    expect(controller.state.report, isNotNull);
    expect(controller.state.error, contains('administradores y organizadores'));
    expect(controller.state.loading, isFalse);
    controller.dispose();
  });

  test('una respuesta antigua no pisa a la más reciente', () async {
    final first = Completer<AuditReport>();
    final second = Completer<AuditReport>();
    final pending = [first, second];
    final repository = FakeAuditRepository((id, draft) => pending.removeAt(0).future);
    final controller = AuditController(repository, query);

    final slow = controller.load();
    final fast = controller.load();

    second.complete(sampleReport(includesDraft: true));
    await fast;
    first.complete(sampleReport());
    await slow;

    expect(controller.state.report?.includesDraft, isTrue);
    controller.dispose();
  });

  test('no actualiza el estado una vez liberado el controlador', () async {
    final completer = Completer<AuditReport>();
    final repository = FakeAuditRepository((id, draft) => completer.future);
    final controller = AuditController(repository, query);

    final loading = controller.load();
    controller.dispose();
    completer.complete(sampleReport());

    await expectLater(loading, completes);
  });
}
