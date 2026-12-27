package com.orchedule.field.domain;

import org.junit.jupiter.api.Test;

import java.time.DayOfWeek;
import java.time.LocalTime;
import java.util.List;
import java.util.Set;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

class FieldWeekCalendarTest {

    private static final UUID SEASON = UUID.randomUUID();
    private static final UUID FIELD = UUID.randomUUID();
    private static final Set<DayOfWeek> DAYS = Set.of(DayOfWeek.MONDAY, DayOfWeek.TUESDAY);
    private static final Set<LocalTime> HOURS = Set.of(LocalTime.of(18, 0), LocalTime.of(19, 0), LocalTime.of(20, 0));

    private static FieldWeekSlot override(DayOfWeek day, int hour, boolean open) {
        return new FieldWeekSlot(SEASON, 1, FIELD, day, LocalTime.of(hour, 0), open);
    }

    @Test
    void withoutOverridesTheBaseOpeningIsUsed() {
        var cells = FieldWeekCalendar.effectiveCells(DAYS, HOURS, List.of());

        assertThat(cells).hasSize(6);
        assertThat(cells.getFirst()).isEqualTo(new FieldWeekCalendar.Cell(DayOfWeek.MONDAY, LocalTime.of(18, 0)));
        assertThat(cells.getLast()).isEqualTo(new FieldWeekCalendar.Cell(DayOfWeek.TUESDAY, LocalTime.of(20, 0)));
    }

    @Test
    void aClosedCellIsRemovedAndTheRestKeepsItsOrder() {
        var cells = FieldWeekCalendar.effectiveCells(DAYS, HOURS, List.of(override(DayOfWeek.MONDAY, 19, false)));

        assertThat(cells).hasSize(5)
                .doesNotContain(new FieldWeekCalendar.Cell(DayOfWeek.MONDAY, LocalTime.of(19, 0)));
        assertThat(cells).isSortedAccordingTo(
                java.util.Comparator.comparing(FieldWeekCalendar.Cell::day).thenComparing(FieldWeekCalendar.Cell::hour));
    }

    @Test
    void anOpenCellOutsideTheBaseOpeningIsAdded() {
        var cells = FieldWeekCalendar.effectiveCells(DAYS, HOURS, List.of(override(DayOfWeek.SATURDAY, 10, true)));

        assertThat(cells).hasSize(7)
                .contains(new FieldWeekCalendar.Cell(DayOfWeek.SATURDAY, LocalTime.of(10, 0)));
        assertThat(cells.getLast().day()).isEqualTo(DayOfWeek.SATURDAY);
    }

    @Test
    void closingAndOpeningTheSameCellFollowsTheOverrideOrder() {
        var cells = FieldWeekCalendar.effectiveCells(DAYS, HOURS, List.of(
                override(DayOfWeek.MONDAY, 18, false),
                override(DayOfWeek.MONDAY, 18, true)));

        assertThat(cells).contains(new FieldWeekCalendar.Cell(DayOfWeek.MONDAY, LocalTime.of(18, 0)));
    }

    @Test
    void aWeekOutsideTheSeasonCalendarIsRejected() {
        assertThatThrownBy(() -> new FieldWeekSlot(SEASON, 61, FIELD, DayOfWeek.MONDAY, LocalTime.of(18, 0), true))
                .isInstanceOf(RuntimeException.class);
    }
}
