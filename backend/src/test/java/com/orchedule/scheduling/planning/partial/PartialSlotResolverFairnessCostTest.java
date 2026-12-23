package com.orchedule.scheduling.planning.partial;

import com.orchedule.scheduling.application.port.FieldScheduleSlot;
import com.orchedule.scheduling.planning.partial.PlanningData.Preferences;
import org.junit.jupiter.api.Test;

import java.time.DayOfWeek;
import java.time.LocalTime;
import java.time.ZoneId;
import java.time.ZonedDateTime;
import java.util.List;
import java.util.Set;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;

class PartialSlotResolverFairnessCostTest {

    private static final UUID FIELD = UUID.randomUUID();
    private static final ZoneId ZONE = ZoneId.of("Europe/Madrid");

    private final Preferences tuesdayAtSeven = new Preferences(
            Set.of(DayOfWeek.TUESDAY), Set.of(LocalTime.of(19, 0)),
            Set.of(DayOfWeek.TUESDAY), Set.of(LocalTime.of(19, 0)), true);

    private static FieldScheduleSlot slot(DayOfWeek day, int hour) {
        return new FieldScheduleSlot(FIELD, day, LocalTime.of(hour, 0));
    }

    @Test
    void aSlotInsideTheOptionsHasNoExtraCost() {
        assertEquals(0, PartialSlotResolver.fallbackExtra(tuesdayAtSeven, slot(DayOfWeek.TUESDAY, 19), 5));
    }

    @Test
    void eachDimensionOutsideTheOptionsAddsTheOutsideCost() {
        assertEquals(PartialSlotResolver.OUTSIDE_COST,
                PartialSlotResolver.fallbackExtra(tuesdayAtSeven, slot(DayOfWeek.WEDNESDAY, 19), 0));
        assertEquals(2 * PartialSlotResolver.OUTSIDE_COST,
                PartialSlotResolver.fallbackExtra(tuesdayAtSeven, slot(DayOfWeek.WEDNESDAY, 21), 0));
    }

    @Test
    void theTeamAlreadyPlacedOutsideItsOptionsPaysMore() {
        int first = PartialSlotResolver.fallbackExtra(tuesdayAtSeven, slot(DayOfWeek.WEDNESDAY, 19), 0);
        int third = PartialSlotResolver.fallbackExtra(tuesdayAtSeven, slot(DayOfWeek.WEDNESDAY, 19), 2);

        assertEquals(first + 2 * PartialSlotResolver.BURDEN_COST, third);
    }

    @Test
    void teamsWithoutUsablePreferencesCostNothing() {
        Preferences invalid = new Preferences(Set.of(), Set.of(), Set.of(), Set.of(), false);

        assertEquals(0, PartialSlotResolver.fallbackExtra(null, slot(DayOfWeek.FRIDAY, 22), 3));
        assertEquals(0, PartialSlotResolver.fallbackExtra(invalid, slot(DayOfWeek.FRIDAY, 22), 3));
        assertEquals(0, PartialSlotResolver.cost(null, slot(DayOfWeek.FRIDAY, 22)));
    }

    @Test
    void theBurdenCountsEarlierGamesOutsideTheOptions() {
        List<ZonedDateTime> played = List.of(
                ZonedDateTime.of(2035, 1, 2, 19, 0, 0, 0, ZONE),
                ZonedDateTime.of(2035, 1, 10, 19, 0, 0, 0, ZONE),
                ZonedDateTime.of(2035, 1, 17, 21, 0, 0, 0, ZONE));

        assertEquals(2, PartialSlotResolver.outsideBefore(tuesdayAtSeven, played));
        assertEquals(0, PartialSlotResolver.outsideBefore(tuesdayAtSeven, null));
    }
}
