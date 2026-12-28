/// First and last start hour a field can be opened to beyond its general opening.
const int kFirstHour = 9;
const int kLastHour = 22;

/// Key of one cell: the day enum name and the hour as `HH:mm`, for example `MONDAY|18:00`.
String cellKey(String day, String hour) => '$day|$hour';

String dayOfKey(String key) => key.split('|').first;

String hourOfKey(String key) => key.split('|').last;

/// The hour as `HH:00`.
String hourLabel(int hour) => '${hour.toString().padLeft(2, '0')}:00';

int? hourNumber(String hhmm) => int.tryParse(hhmm.split(':').first);

String _time(Object? value) {
  final text = value.toString();
  return text.length >= 5 ? text.substring(0, 5) : text;
}

/// One field in one season week: its general opening, the cells it really offers that week,
/// and the changes from the general opening behind them.
class FieldWeekCells {
  const FieldWeekCells({
    required this.fieldId,
    required this.fieldName,
    required this.baseDays,
    required this.baseHours,
    required this.openCells,
    required this.overrides,
  });

  factory FieldWeekCells.fromJson(Map<String, dynamic> json) {
    return FieldWeekCells(
      fieldId: json['fieldId'].toString(),
      fieldName: json['fieldName']?.toString() ?? '',
      baseDays: {for (final day in (json['baseDays'] as List? ?? const [])) day.toString()},
      baseHours: {for (final hour in (json['baseHours'] as List? ?? const [])) _time(hour)},
      openCells: {
        for (final cell in (json['openCells'] as List? ?? const []))
          cellKey((cell as Map)['day'].toString(), _time(cell['hour'])),
      },
      overrides: {
        for (final item in (json['overrides'] as List? ?? const []))
          cellKey((item as Map)['day'].toString(), _time(item['hour'])): item['open'] == true,
      },
    );
  }

  final String fieldId;
  final String fieldName;

  /// Days of the general opening, as enum names.
  final Set<String> baseDays;

  /// Hours of the general opening, as `HH:mm`.
  final Set<String> baseHours;

  /// Cells the field offers this week.
  final Set<String> openCells;

  /// Cells that differ from the general opening this week: true opens one, false closes one.
  final Map<String, bool> overrides;

  bool isBase(String day, String hour) => baseDays.contains(day) && baseHours.contains(hour);

  bool get hasChanges => overrides.isNotEmpty;
}

/// What a cell looks like and means.
enum WeekCellState {
  /// Open, as in the general opening.
  baseOpen,

  /// Open only because this week adds it.
  extraOpen,

  /// Normally open, closed only this week.
  closedThisWeek,

  /// Closed, as in the general opening.
  closed,
}

WeekCellState weekCellState(FieldWeekCells cells, Set<String> open, String day, String hour) {
  final isOpen = open.contains(cellKey(day, hour));
  final isBase = cells.isBase(day, hour);
  if (isOpen) {
    return isBase ? WeekCellState.baseOpen : WeekCellState.extraOpen;
  }
  return isBase ? WeekCellState.closedThisWeek : WeekCellState.closed;
}

/// The cells being edited for one field, before saving.
class WeekCellsDraft {
  WeekCellsDraft(this.cells) : open = {...cells.openCells};

  final FieldWeekCells cells;
  final Set<String> open;

  bool get dirty => open.length != cells.openCells.length || !open.containsAll(cells.openCells);

  void toggle(String key) {
    if (!open.remove(key)) {
      open.add(key);
    }
  }

  /// Closes the whole day when every listed hour is open, otherwise opens them all.
  void toggleDay(String day, Iterable<String> hours) {
    _toggleAll([for (final hour in hours) cellKey(day, hour)]);
  }

  /// Closes the whole hour when it is open on every listed day, otherwise opens it on all of them.
  void toggleHour(String hour, Iterable<String> days) {
    _toggleAll([for (final day in days) cellKey(day, hour)]);
  }

  /// Back to what is saved.
  void discard() {
    open
      ..clear()
      ..addAll(cells.openCells);
  }

  /// Back to the general opening of the field.
  void useGeneralOpening() {
    open.clear();
    for (final day in cells.baseDays) {
      for (final hour in cells.baseHours) {
        open.add(cellKey(day, hour));
      }
    }
  }

  void _toggleAll(List<String> keys) {
    if (keys.every(open.contains)) {
      open.removeAll(keys);
    } else {
      open.addAll(keys);
    }
  }
}
