/// How a team rates one day or one hour.
enum Pref { first, second, excluded }

/// One line of the "checks before saving" list.
class PreferenceCheck {
  const PreferenceCheck(this.title, this.ok, this.detail);

  final String title;
  final bool ok;
  final String detail;
}

/// Raised when the server refuses to save; [message] is ready to show.
class PreferenceSaveException implements Exception {
  const PreferenceSaveException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// The preferences of one team being edited, with the rules the server applies to them.
///
/// Days use the enum names (`MONDAY`) and hours the enum names of the team module (`H18_00`). A team must exclude
/// exactly one option, a day or an hour, and needs at least 3 days as first choice; when the excluded option is a
/// day it also needs at least 4 hours as first choice.
class PreferenceDraft {
  PreferenceDraft({required Map<String, Pref> days, required Map<String, Pref> hours})
      : days = Map<String, Pref>.of(days),
        hours = Map<String, Pref>.of(hours);

  /// Everything as first choice and nothing excluded: the starting point of a team without preferences.
  factory PreferenceDraft.fresh({required List<String> days, required List<String> hours}) {
    return PreferenceDraft(
      days: {for (final day in days) day: Pref.first},
      hours: {for (final hour in hours) hour: Pref.first},
    );
  }

  factory PreferenceDraft.fromSaved({
    required List<String> days,
    required List<String> hours,
    required Map<String, String> dayPriorities,
    required Map<String, String> hourPriorities,
    String? excludedDay,
    String? excludedHour,
  }) {
    Pref pick(String key, String? excluded, Map<String, String> priorities) {
      if (key == excluded) {
        return Pref.excluded;
      }
      return priorities[key] == 'SECOND' ? Pref.second : Pref.first;
    }

    return PreferenceDraft(
      days: {for (final day in days) day: pick(day, excludedDay, dayPriorities)},
      hours: {for (final hour in hours) hour: pick(hour, excludedHour, hourPriorities)},
    );
  }

  final Map<String, Pref> days;
  final Map<String, Pref> hours;

  PreferenceDraft withDay(String day, Pref pref) => _with(day, pref, isDay: true);

  PreferenceDraft withHour(String hour, Pref pref) => _with(hour, pref, isDay: false);

  PreferenceDraft _with(String key, Pref pref, {required bool isDay}) {
    final nextDays = Map<String, Pref>.of(days);
    final nextHours = Map<String, Pref>.of(hours);

    if (pref == Pref.excluded) {
      for (final other in nextDays.keys.toList()) {
        if (nextDays[other] == Pref.excluded) {
          nextDays[other] = Pref.first;
        }
      }
      for (final other in nextHours.keys.toList()) {
        if (nextHours[other] == Pref.excluded) {
          nextHours[other] = Pref.first;
        }
      }
    }

    (isDay ? nextDays : nextHours)[key] = pref;
    return PreferenceDraft(days: nextDays, hours: nextHours);
  }

  String? get excludedDay {
    for (final entry in days.entries) {
      if (entry.value == Pref.excluded) {
        return entry.key;
      }
    }
    return null;
  }

  String? get excludedHour {
    for (final entry in hours.entries) {
      if (entry.value == Pref.excluded) {
        return entry.key;
      }
    }
    return null;
  }

  int get firstDays => days.values.where((p) => p == Pref.first).length;

  int get firstHours => hours.values.where((p) => p == Pref.first).length;

  List<PreferenceCheck> get checks {
    final excluded = (excludedDay != null ? 1 : 0) + (excludedHour != null ? 1 : 0);

    return [
      PreferenceCheck(
        'Una opción excluida',
        excluded == 1,
        excluded == 1 ? 'Hecho' : 'Excluye un día o una hora',
      ),
      PreferenceCheck('Al menos 3 días en primera', firstDays >= 3, '$firstDays de 3'),
      if (excludedDay != null)
        PreferenceCheck('Al menos 4 horas en primera', firstHours >= 4, '$firstHours de 4'),
    ];
  }

  bool get valid => checks.every((check) => check.ok);

  bool sameAs(PreferenceDraft other) {
    bool same(Map<String, Pref> a, Map<String, Pref> b) {
      if (a.length != b.length) {
        return false;
      }
      for (final entry in a.entries) {
        if (b[entry.key] != entry.value) {
          return false;
        }
      }
      return true;
    }

    return same(days, other.days) && same(hours, other.hours);
  }

  /// Body of `PUT /teams/{id}/preferences`. Only call it when [valid] is true.
  Map<String, dynamic> toRequest(String competitionId) {
    final day = excludedDay;

    return {
      'competitionId': competitionId,
      'restrictionType': day != null ? 'EXCLUDED_DAY' : 'EXCLUDED_HOUR',
      'excludedDay': day,
      'excludedHour': excludedHour,
      'dayPreferences': [
        for (final entry in days.entries)
          if (entry.value != Pref.excluded)
            {'day': entry.key, 'priority': entry.value == Pref.first ? 'FIRST' : 'SECOND'},
      ],
      'timePreferences': [
        for (final entry in hours.entries)
          if (entry.value != Pref.excluded)
            {'hour': entry.key, 'priority': entry.value == Pref.first ? 'FIRST' : 'SECOND'},
      ],
    };
  }
}
