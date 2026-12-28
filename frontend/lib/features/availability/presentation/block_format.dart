String _two(int value) => value.toString().padLeft(2, '0');

String blockDate(DateTime date) => '${_two(date.day)}/${_two(date.month)}/${date.year}';

String blockTime(DateTime time) => '${_two(time.hour)}:${_two(time.minute)}';

bool isMidnight(DateTime value) => value.hour == 0 && value.minute == 0 && value.second == 0;

bool _sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

/// Text of the period of a block. Both instants must already be in the time zone shown to the user.
///
/// A block that starts and ends at midnight is a whole-day block whose end is exclusive,
/// so "10/03 00:00 to 12/03 00:00" is shown as the 10th and the 11th.
String blockPeriodText(DateTime start, DateTime end) {
  if (isMidnight(start) && isMidnight(end) && end.isAfter(start)) {
    final lastDay = DateTime(end.year, end.month, end.day - 1);

    return _sameDay(start, lastDay)
        ? 'Todo el día ${blockDate(start)}'
        : 'Del ${blockDate(start)} al ${blockDate(lastDay)}, todo el día';
  }

  if (_sameDay(start, end)) {
    return '${blockDate(start)}, de ${blockTime(start)} a ${blockTime(end)}';
  }

  return 'Del ${blockDate(start)} ${blockTime(start)} al ${blockDate(end)} ${blockTime(end)}';
}

/// Offset of a time zone, for example "UTC+01:00".
String utcOffsetText(Duration offset) {
  final sign = offset.isNegative ? '-' : '+';
  final total = offset.abs();

  return 'UTC$sign${_two(total.inHours)}:${_two(total.inMinutes % 60)}';
}
