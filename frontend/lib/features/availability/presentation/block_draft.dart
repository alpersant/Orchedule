import '../domain/availability_block.dart';
import 'block_format.dart';

/// What the user is typing in the block form, and the instants it means.
///
/// Dates are chosen as whole days in the time zone of the device. A whole-day block runs from the start of the
/// first day to the start of the day after the last one, so the last day is included.
class BlockDraft {
  BlockDraft({
    this.scope = BlockScope.team,
    this.referenceId,
    DateTime? startDate,
    DateTime? endDate,
    this.allDay = true,
    this.startMinutes = 18 * 60,
    this.endMinutes = 22 * 60,
    this.reason = '',
  })  : startDate = _day(startDate ?? DateTime.now()),
        endDate = _day(endDate ?? startDate ?? DateTime.now());

  BlockScope scope;
  String? referenceId;
  DateTime startDate;
  DateTime endDate;
  bool allDay;

  /// Minutes since midnight; used only when [allDay] is false.
  int startMinutes;
  int endMinutes;
  String reason;

  factory BlockDraft.fromBlock(AvailabilityBlock block) {
    final start = block.startAt.toLocal();
    final end = block.endAt.toLocal();
    final wholeDays = isMidnight(start) && isMidnight(end) && end.isAfter(start);

    return BlockDraft(
      scope: block.scope,
      referenceId: block.referenceId,
      startDate: start,
      endDate: wholeDays ? DateTime(end.year, end.month, end.day - 1) : end,
      allDay: wholeDays,
      startMinutes: start.hour * 60 + start.minute,
      endMinutes: end.hour * 60 + end.minute,
      reason: block.reason ?? '',
    );
  }

  static DateTime _day(DateTime value) => DateTime(value.year, value.month, value.day);

  DateTime get start => allDay
      ? startDate
      : DateTime(startDate.year, startDate.month, startDate.day, startMinutes ~/ 60, startMinutes % 60);

  DateTime get end => allDay
      ? DateTime(endDate.year, endDate.month, endDate.day + 1)
      : DateTime(endDate.year, endDate.month, endDate.day, endMinutes ~/ 60, endMinutes % 60);

  /// The first problem found, or null when the draft can be saved.
  String? validate() {
    final reference = referenceId;

    if (reference == null || reference.isEmpty) {
      return scope == BlockScope.team ? 'Elige el equipo.' : 'Elige la instalación.';
    }
    if (!end.isAfter(start)) {
      return allDay ? 'El último día no puede ser anterior al primero.' : 'El fin debe ser posterior al inicio.';
    }
    if (reason.trim().length > 255) {
      return 'El motivo no puede superar los 255 caracteres.';
    }

    return null;
  }
}
