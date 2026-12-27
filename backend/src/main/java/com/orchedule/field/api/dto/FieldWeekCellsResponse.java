package com.orchedule.field.api.dto;

import com.orchedule.field.application.FieldWeekView;
import com.orchedule.field.domain.FieldWeekSlot;

import java.time.DayOfWeek;
import java.time.LocalTime;
import java.util.Comparator;
import java.util.List;
import java.util.UUID;

/** One field in one week: its base opening, the cells it offers, and the overrides behind them. */
public record FieldWeekCellsResponse(
        UUID fieldId,
        String fieldName,
        UUID venueId,
        List<DayOfWeek> baseDays,
        List<LocalTime> baseHours,
        List<FieldCellDto> openCells,
        List<CellOverride> overrides
) {

    public record CellOverride(DayOfWeek day, LocalTime hour, boolean open) {
        static CellOverride from(FieldWeekSlot slot) {
            return new CellOverride(slot.day(), slot.hour(), slot.open());
        }
    }

    public static FieldWeekCellsResponse from(FieldWeekView view) {
        var field = view.field();
        return new FieldWeekCellsResponse(
                field.getId(),
                field.getName(),
                field.getVenueId(),
                field.getOpenDays().stream().sorted().toList(),
                field.getOpenHours().stream().sorted().toList(),
                view.openCells().stream().map(FieldCellDto::from).toList(),
                view.overrides().stream()
                        .sorted(Comparator.comparing(FieldWeekSlot::day).thenComparing(FieldWeekSlot::hour))
                        .map(CellOverride::from)
                        .toList());
    }
}
