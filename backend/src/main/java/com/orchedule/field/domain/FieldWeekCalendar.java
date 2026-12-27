package com.orchedule.field.domain;

import java.time.DayOfWeek;
import java.time.LocalTime;
import java.util.ArrayList;
import java.util.Collection;
import java.util.Comparator;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Set;

/** Works out which cells a field really offers in a given week. */
public final class FieldWeekCalendar {

    /** A day and an hour. */
    public record Cell(DayOfWeek day, LocalTime hour) {}

    private static final Comparator<Cell> BY_DAY_THEN_HOUR =
            Comparator.comparing(Cell::day).thenComparing(Cell::hour);

    private FieldWeekCalendar() {}

    /**
     * The base opening (every open day at every open hour) with the week's overrides applied: closed cells are
     * removed and extra open cells are added. The result is sorted by day and hour.
     */
    public static List<Cell> effectiveCells(Set<DayOfWeek> openDays,
                                            Set<LocalTime> openHours,
                                            Collection<FieldWeekSlot> overrides) {
        Set<Cell> cells = new LinkedHashSet<>();
        for (DayOfWeek day : openDays) {
            for (LocalTime hour : openHours) {
                cells.add(new Cell(day, hour));
            }
        }
        for (FieldWeekSlot override : overrides) {
            Cell cell = new Cell(override.day(), override.hour());
            if (override.open()) {
                cells.add(cell);
            } else {
                cells.remove(cell);
            }
        }
        List<Cell> sorted = new ArrayList<>(cells);
        sorted.sort(BY_DAY_THEN_HOUR);
        return sorted;
    }
}
