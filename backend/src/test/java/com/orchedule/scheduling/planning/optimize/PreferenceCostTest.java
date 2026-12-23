package com.orchedule.scheduling.planning.optimize;

import com.orchedule.scheduling.planning.partial.PlanningData.Preferences;
import org.junit.jupiter.api.Test;

import java.time.DayOfWeek;
import java.time.LocalTime;
import java.util.Set;

import static org.junit.jupiter.api.Assertions.assertEquals;

class PreferenceCostTest {

    private final Preferences preferences = new Preferences(
            Set.of(DayOfWeek.TUESDAY, DayOfWeek.WEDNESDAY), Set.of(LocalTime.of(19, 0), LocalTime.of(20, 0)),
            Set.of(DayOfWeek.TUESDAY), Set.of(LocalTime.of(19, 0)), true);

    @Test
    void firstChoiceCostsNothing() {
        assertEquals(0, PreferenceCost.of(preferences, DayOfWeek.TUESDAY, LocalTime.of(19, 0)));
    }

    @Test
    void secondChoiceCostsTenPerDimension() {
        assertEquals(PreferenceCost.SECOND_CHOICE, PreferenceCost.of(preferences, DayOfWeek.WEDNESDAY, LocalTime.of(19, 0)));
        assertEquals(2 * PreferenceCost.SECOND_CHOICE, PreferenceCost.of(preferences, DayOfWeek.WEDNESDAY, LocalTime.of(20, 0)));
    }

    @Test
    void outsideTheOptionsCostsTheOutsidePriceInsteadOfNothing() {
        int outsideDay = PreferenceCost.of(preferences, DayOfWeek.FRIDAY, LocalTime.of(19, 0));

        assertEquals(PreferenceCost.SECOND_CHOICE + PreferenceCost.OUTSIDE, outsideDay);
    }

    @Test
    void teamsWithoutUsablePreferencesHaveNothingToMiss() {
        assertEquals(0, PreferenceCost.of(null, DayOfWeek.FRIDAY, LocalTime.of(22, 0)));
        assertEquals(0, PreferenceCost.of(new Preferences(Set.of(), Set.of(), Set.of(), Set.of(), false),
                DayOfWeek.FRIDAY, LocalTime.of(22, 0)));
    }
}
