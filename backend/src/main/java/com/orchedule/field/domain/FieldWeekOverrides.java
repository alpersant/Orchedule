package com.orchedule.field.domain;

import com.orchedule.field.application.exception.InvalidFieldException;

import java.time.DayOfWeek;
import java.time.LocalTime;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.Collection;
import java.util.Comparator;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Set;
import java.util.UUID;

/**
 * Turns the cells a field should offer in a week into the overrides to store: only the differences from the
 * field's base opening are kept, so a week that matches the base leaves no rows.
 */
public final class FieldWeekOverrides {

    /** Hours that can be opened beyond a field's base opening: on the hour, from 09:00 to 22:00. */
    public static final LocalTime FIRST_HOUR = LocalTime.of(9, 0);
    public static final LocalTime LAST_HOUR = LocalTime.of(22, 0);

    private static final Comparator<FieldWeekSlot> BY_DAY_THEN_HOUR =
            Comparator.comparing(FieldWeekSlot::day).thenComparing(FieldWeekSlot::hour);

    private FieldWeekOverrides() {}

    public static List<FieldWeekSlot> between(UUID seasonId,
                                              int weekNumber,
                                              UUID fieldId,
                                              Set<DayOfWeek> baseDays,
                                              Set<LocalTime> baseHours,
                                              Collection<FieldWeekCalendar.Cell> desired) {
        Set<FieldWeekCalendar.Cell> base = new LinkedHashSet<>();
        for (DayOfWeek day : baseDays) {
            for (LocalTime hour : baseHours) {
                base.add(new FieldWeekCalendar.Cell(day, hour));
            }
        }
        Set<FieldWeekCalendar.Cell> wanted = new LinkedHashSet<>(desired);

        List<FieldWeekSlot> overrides = new ArrayList<>();
        for (FieldWeekCalendar.Cell cell : base) {
            if (!wanted.contains(cell)) {
                overrides.add(new FieldWeekSlot(seasonId, weekNumber, fieldId, cell.day(), cell.hour(), false));
            }
        }
        for (FieldWeekCalendar.Cell cell : wanted) {
            if (!base.contains(cell)) {
                validateExtraHour(cell.hour());
                overrides.add(new FieldWeekSlot(seasonId, weekNumber, fieldId, cell.day(), cell.hour(), true));
            }
        }
        overrides.sort(BY_DAY_THEN_HOUR);
        return overrides;
    }

    private static void validateExtraHour(LocalTime hour) {
        boolean onTheHour = hour.equals(hour.truncatedTo(ChronoUnit.HOURS));
        if (!onTheHour || hour.isBefore(FIRST_HOUR) || hour.isAfter(LAST_HOUR)) {
            throw new InvalidFieldException(
                    "Hours opened beyond the field's base opening must be on the hour, between 09:00 and 22:00");
        }
    }
}
