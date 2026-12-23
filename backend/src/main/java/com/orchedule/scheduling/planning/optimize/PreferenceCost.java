package com.orchedule.scheduling.planning.optimize;

import com.orchedule.scheduling.planning.partial.PlanningData.Preferences;

import java.time.DayOfWeek;
import java.time.LocalTime;

/**
 * Cost of placing one team in a slot, from that team's own preferences.
 *
 * <p>It mirrors the cost used by the round planner: 10 for a day or an hour that is allowed but not first
 * choice, and 100 more when the day or the hour is not among the team's options. A team without usable
 * preferences has nothing to miss, so its cost is always 0.</p>
 */
public final class PreferenceCost {

    /** Extra cost of a day or an hour outside the team's options. */
    public static final int OUTSIDE = 100;
    /** Cost of a day or an hour that is allowed but not first choice. */
    public static final int SECOND_CHOICE = 10;

    private PreferenceCost() {
    }

    public static int of(Preferences preferences, DayOfWeek day, LocalTime hour) {
        if (preferences == null || !preferences.valid()) {
            return 0;
        }

        int cost = 0;
        cost += preferences.firstDays().contains(day) ? 0 : SECOND_CHOICE;
        cost += preferences.days().contains(day) ? 0 : OUTSIDE;
        cost += preferences.firstHours().contains(hour) ? 0 : SECOND_CHOICE;
        cost += preferences.hours().contains(hour) ? 0 : OUTSIDE;
        return cost;
    }
}
