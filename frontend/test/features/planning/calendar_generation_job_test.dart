import 'package:flutter_test/flutter_test.dart';

import '../../../lib/features/planning/data/calendar_generation_api.dart';

void main() {
  test('reads a finished generation', () {
    final job = CalendarGenerationJob.fromJson({
      'id': 'job-1',
      'seasonId': 'season-1',
      'status': 'SUCCEEDED',
      'rounds': 23,
      'placed': 270,
      'pending': 6,
      'outsidePreferences': 13,
      'optimal': false,
      'legacyEngine': false,
      'solveSeconds': 60.8,
      'message': '270 partidos colocados, 6 pendientes.',
      'seen': false,
    });

    expect(job.succeeded, isTrue);
    expect(job.active, isFalse);
    expect(job.placed, 270);
    expect(job.outsidePreferences, 13);
    expect(job.solveSeconds, closeTo(60.8, 0.01));
    expect(job.seen, isFalse);
  });

  test('a queued generation is active and has no result yet', () {
    final job = CalendarGenerationJob.fromJson({
      'id': 'job-2',
      'seasonId': 'season-1',
      'status': 'QUEUED',
      'seen': false,
    });

    expect(job.active, isTrue);
    expect(job.succeeded, isFalse);
    expect(job.placed, isNull);
  });

  test('a failed generation keeps its message', () {
    final job = CalendarGenerationJob.fromJson({
      'id': 'job-3',
      'seasonId': 'season-1',
      'status': 'FAILED',
      'message': 'El calendario ha cambiado mientras se generaba.',
      'seen': true,
    });

    expect(job.failed, isTrue);
    expect(job.active, isFalse);
    expect(job.message, contains('ha cambiado'));
  });
}
