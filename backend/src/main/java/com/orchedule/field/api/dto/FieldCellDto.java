package com.orchedule.field.api.dto;

import com.orchedule.field.domain.FieldWeekCalendar;
import jakarta.validation.constraints.NotNull;

import java.time.DayOfWeek;
import java.time.LocalTime;

/** A day and an hour of a field. */
public record FieldCellDto(@NotNull DayOfWeek day, @NotNull LocalTime hour) {

    public static FieldCellDto from(FieldWeekCalendar.Cell cell) {
        return new FieldCellDto(cell.day(), cell.hour());
    }

    public FieldWeekCalendar.Cell toCell() {
        return new FieldWeekCalendar.Cell(day, hour);
    }
}
