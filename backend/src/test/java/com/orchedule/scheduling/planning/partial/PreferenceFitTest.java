package com.orchedule.scheduling.planning.partial;

import com.orchedule.scheduling.planning.partial.PlanningData.Preferences;
import org.junit.jupiter.api.Test;

import java.time.DayOfWeek;
import java.time.LocalTime;
import java.util.Set;

import static org.junit.jupiter.api.Assertions.assertEquals;

class PreferenceFitTest {

    private static final LocalTime NINE_TEN = LocalTime.of(19, 0);
    private static final LocalTime EIGHT_TEN = LocalTime.of(20, 0);

    private final Preferences preferences = new Preferences(
            Set.of(DayOfWeek.TUESDAY, DayOfWeek.WEDNESDAY),
            Set.of(NINE_TEN, EIGHT_TEN),
            Set.of(DayOfWeek.TUESDAY),
            Set.of(NINE_TEN),
            true);

    @Test
    void firstChoiceWhenBothDayAndHourAreFirstChoice() {
        assertEquals(PreferenceFit.FIRST, PreferenceFit.of(preferences, DayOfWeek.TUESDAY, NINE_TEN));
    }

    @Test
    void secondChoiceWhenAllowedButNotFirstChoice() {
        assertEquals(PreferenceFit.SECOND, PreferenceFit.of(preferences, DayOfWeek.WEDNESDAY, NINE_TEN));
        assertEquals(PreferenceFit.SECOND, PreferenceFit.of(preferences, DayOfWeek.TUESDAY, EIGHT_TEN));
    }

    @Test
    void outsideWhenTheDayOrTheHourIsNotAnOption() {
        assertEquals(PreferenceFit.OUTSIDE, PreferenceFit.of(preferences, DayOfWeek.FRIDAY, NINE_TEN));
        assertEquals(PreferenceFit.OUTSIDE, PreferenceFit.of(preferences, DayOfWeek.TUESDAY, LocalTime.of(22, 0)));
    }

    @Test
    void unknownWithoutUsablePreferences() {
        assertEquals(PreferenceFit.UNKNOWN, PreferenceFit.of(null, DayOfWeek.TUESDAY, NINE_TEN));

        Preferences invalid = new Preferences(Set.of(), Set.of(), Set.of(), Set.of(), false);
        assertEquals(PreferenceFit.UNKNOWN, PreferenceFit.of(invalid, DayOfWeek.TUESDAY, NINE_TEN));
    }
}
