import 'package:flutter_test/flutter_test.dart';

import '../../../lib/features/availability/domain/availability_block.dart';
import '../../../lib/features/availability/presentation/block_draft.dart';
import '../../../lib/features/availability/presentation/block_format.dart';

void main() {
  group('BlockDraft', () {
    test('a whole-day block includes the last day', () {
      final draft = BlockDraft(
        referenceId: 't1',
        startDate: DateTime(2027, 3, 10),
        endDate: DateTime(2027, 3, 12),
      );

      expect(draft.start, DateTime(2027, 3, 10));
      expect(draft.end, DateTime(2027, 3, 13));
      expect(draft.validate(), isNull);
    });

    test('a block with hours runs from the first start to the last end', () {
      final draft = BlockDraft(
        referenceId: 't1',
        startDate: DateTime(2027, 3, 10),
        endDate: DateTime(2027, 3, 10),
        allDay: false,
        startMinutes: 18 * 60,
        endMinutes: 20 * 60 + 30,
      );

      expect(draft.start, DateTime(2027, 3, 10, 18));
      expect(draft.end, DateTime(2027, 3, 10, 20, 30));
      expect(draft.validate(), isNull);
    });

    test('it asks for an element, a valid period and a short reason', () {
      expect(BlockDraft().validate(), 'Elige el equipo.');
      expect(BlockDraft(scope: BlockScope.venue).validate(), 'Elige la instalación.');

      final backwards = BlockDraft(
        referenceId: 't1',
        startDate: DateTime(2027, 3, 12),
        endDate: DateTime(2027, 3, 10),
      );
      expect(backwards.validate(), 'El último día no puede ser anterior al primero.');

      final reversedHours = BlockDraft(
        referenceId: 't1',
        startDate: DateTime(2027, 3, 10),
        endDate: DateTime(2027, 3, 10),
        allDay: false,
        startMinutes: 20 * 60,
        endMinutes: 18 * 60,
      );
      expect(reversedHours.validate(), 'El fin debe ser posterior al inicio.');

      final longReason = BlockDraft(referenceId: 't1', reason: 'x' * 256);
      expect(longReason.validate(), 'El motivo no puede superar los 255 caracteres.');
    });

    test('an existing whole-day block is read back as whole days', () {
      final block = AvailabilityBlock(
        id: 'b1',
        scope: BlockScope.venue,
        referenceId: 'v1',
        startAt: DateTime(2027, 3, 10).toUtc(),
        endAt: DateTime(2027, 3, 13).toUtc(),
        status: 'BLOCKED',
        active: true,
        reason: 'Obras',
      );

      final draft = BlockDraft.fromBlock(block);

      expect(draft.allDay, isTrue);
      expect(draft.startDate, DateTime(2027, 3, 10));
      expect(draft.endDate, DateTime(2027, 3, 12));
      expect(draft.scope, BlockScope.venue);
      expect(draft.reason, 'Obras');
      expect(draft.end, DateTime(2027, 3, 13));
    });

    test('an existing block with hours keeps its hours', () {
      final block = AvailabilityBlock(
        id: 'b1',
        scope: BlockScope.team,
        referenceId: 't1',
        startAt: DateTime(2027, 3, 10, 18).toUtc(),
        endAt: DateTime(2027, 3, 10, 20, 30).toUtc(),
        status: 'BLOCKED',
        active: true,
      );

      final draft = BlockDraft.fromBlock(block);

      expect(draft.allDay, isFalse);
      expect(draft.startMinutes, 18 * 60);
      expect(draft.endMinutes, 20 * 60 + 30);
    });
  });

  group('period text', () {
    test('whole days', () {
      expect(blockPeriodText(DateTime(2027, 3, 10), DateTime(2027, 3, 11)), 'Todo el día 10/03/2027');
      expect(
        blockPeriodText(DateTime(2027, 3, 10), DateTime(2027, 3, 13)),
        'Del 10/03/2027 al 12/03/2027, todo el día',
      );
    });

    test('hours on one day and across days', () {
      expect(
        blockPeriodText(DateTime(2027, 3, 10, 18), DateTime(2027, 3, 10, 20, 30)),
        '10/03/2027, de 18:00 a 20:30',
      );
      expect(
        blockPeriodText(DateTime(2027, 3, 10, 22), DateTime(2027, 3, 11, 2)),
        'Del 10/03/2027 22:00 al 11/03/2027 02:00',
      );
    });

    test('offset of a time zone', () {
      expect(utcOffsetText(const Duration(hours: 1)), 'UTC+01:00');
      expect(utcOffsetText(const Duration(hours: -3, minutes: -30)), 'UTC-03:30');
    });
  });
}
