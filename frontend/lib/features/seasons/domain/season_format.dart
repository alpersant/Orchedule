import 'season.dart';

const List<String> _months = [
  'ene',
  'feb',
  'mar',
  'abr',
  'may',
  'jun',
  'jul',
  'ago',
  'sep',
  'oct',
  'nov',
  'dic',
];

String _day(DateTime date) => '${date.day} ${_months[date.month - 1]}';

/// "26 oct – 22 nov 2026"; the year is written on both dates only when the season spans two years.
String seasonRange(DateTime start, DateTime end) {
  if (start.year == end.year) {
    return '${_day(start)} – ${_day(end)} ${end.year}';
  }
  return '${_day(start)} ${start.year} – ${_day(end)} ${end.year}';
}

int seasonWeeks(DateTime start, DateTime end) {
  final days = end.difference(start).inDays;
  return days <= 0 ? 1 : (days / 7).ceil();
}

/// "26 oct – 22 nov 2026 · 4 sem."
String seasonPeriodLabel(Season season) =>
    '${seasonRange(season.startDate, season.endDate)} · ${seasonWeeks(season.startDate, season.endDate)} sem.';
