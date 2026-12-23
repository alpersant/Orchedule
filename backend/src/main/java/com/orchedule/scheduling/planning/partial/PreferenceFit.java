package com.orchedule.scheduling.planning.partial;

import com.orchedule.scheduling.planning.partial.PlanningData.Preferences;

import java.time.DayOfWeek;
import java.time.LocalTime;

/**
 * How a game slot fits the preferences of one team.
 *
 * <p>Preferences are soft: a game is always scheduled, and this value is only data for the organizer.
 * {@code FIRST} means first choice for both day and hour, {@code SECOND} means allowed but not first choice,
 * {@code OUTSIDE} means the day or the hour is not among the team's options, and {@code UNKNOWN} means the
 * team has no usable preferences.</p>
 */
public enum PreferenceFit {
    FIRST,
    SECOND,
    OUTSIDE,
    UNKNOWN;

    public static PreferenceFit of(Preferences preferences, DayOfWeek day, LocalTime hour) {
        if (preferences == null || !preferences.valid()) {
            return UNKNOWN;
        }
        if (!preferences.days().contains(day) || !preferences.hours().contains(hour)) {
            return OUTSIDE;
        }
        return preferences.firstDays().contains(day) && preferences.firstHours().contains(hour) ? FIRST : SECOND;
    }
}
