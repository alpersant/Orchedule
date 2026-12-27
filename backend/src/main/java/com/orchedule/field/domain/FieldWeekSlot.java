package com.orchedule.field.domain;

import java.time.DayOfWeek;
import java.time.LocalTime;
import java.util.Objects;
import java.util.UUID;

/**
 * One cell (day and hour) of a field in one season week that differs from the field's base opening.
 *
 * <p>{@code open = false} closes a cell the field normally opens; {@code open = true} opens a cell it normally
 * does not. A cell without an override follows the base opening.
 */
public record FieldWeekSlot(UUID seasonId, int weekNumber, UUID fieldId, DayOfWeek day, LocalTime hour, boolean open) {

    public FieldWeekSlot {
        Objects.requireNonNull(seasonId, "seasonId");
        Objects.requireNonNull(fieldId, "fieldId");
        Objects.requireNonNull(day, "day");
        Objects.requireNonNull(hour, "hour");
        FieldValidator.validateWeekNumber(weekNumber);
    }
}
