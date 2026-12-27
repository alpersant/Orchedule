package com.orchedule.field.domain;

import com.orchedule.field.application.exception.InvalidFieldException;
import org.junit.jupiter.api.Test;

import java.time.DayOfWeek;
import java.time.LocalTime;
import java.util.List;
import java.util.Set;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

class FieldWeekOverridesTest {

    private static final UUID SEASON = UUID.randomUUID();
    private static final UUID FIELD = UUID.randomUUID();
    private static final Set<DayOfWeek> DAYS = Set.of(DayOfWeek.MONDAY, DayOfWeek.TUESDAY);
    private static final Set<LocalTime> HOURS = Set.of(LocalTime.of(18, 0), LocalTime.of(19, 0));

    private static FieldWeekCalendar.Cell cell(DayOfWeek day, int hour) {
        return new FieldWeekCalendar.Cell(day, LocalTime.of(hour, 0));
    }

    private static List<FieldWeekSlot> between(List<FieldWeekCalendar.Cell> desired) {
        return FieldWeekOverrides.between(SEASON, 2, FIELD, DAYS, HOURS, desired);
    }

    private static final List<FieldWeekCalendar.Cell> BASE = List.of(
            cell(DayOfWeek.MONDAY, 18), cell(DayOfWeek.MONDAY, 19),
            cell(DayOfWeek.TUESDAY, 18), cell(DayOfWeek.TUESDAY, 19));

    @Test
    void aWeekThatMatchesTheBaseOpeningLeavesNoOverrides() {
        assertThat(between(BASE)).isEmpty();
    }

    @Test
    void cellsTheFieldNormallyOpensButTheWeekDoesNotBecomeClosedOverrides() {
        var overrides = between(List.of(
                cell(DayOfWeek.MONDAY, 18), cell(DayOfWeek.MONDAY, 19), cell(DayOfWeek.TUESDAY, 18)));

        assertThat(overrides).hasSize(1);
        assertThat(overrides.getFirst().day()).isEqualTo(DayOfWeek.TUESDAY);
        assertThat(overrides.getFirst().hour()).isEqualTo(LocalTime.of(19, 0));
        assertThat(overrides.getFirst().open()).isFalse();
    }

    @Test
    void cellsBeyondTheBaseOpeningBecomeOpenOverrides() {
        var desired = new java.util.ArrayList<>(BASE);
        desired.add(cell(DayOfWeek.SATURDAY, 10));

        var overrides = between(desired);

        assertThat(overrides).hasSize(1);
        assertThat(overrides.getFirst().day()).isEqualTo(DayOfWeek.SATURDAY);
        assertThat(overrides.getFirst().open()).isTrue();
    }

    @Test
    void anEmptyWeekClosesEveryBaseCell() {
        assertThat(between(List.of())).hasSize(4).allMatch(slot -> !slot.open());
    }

    @Test
    void anExtraHourMustBeOnTheHourBetweenNineAndTen() {
        var early = new java.util.ArrayList<>(BASE);
        early.add(cell(DayOfWeek.SATURDAY, 8));
        var late = new java.util.ArrayList<>(BASE);
        late.add(cell(DayOfWeek.SATURDAY, 23));
        var half = new java.util.ArrayList<>(BASE);
        half.add(new FieldWeekCalendar.Cell(DayOfWeek.SATURDAY, LocalTime.of(10, 30)));

        assertThatThrownBy(() -> between(early)).isInstanceOf(InvalidFieldException.class);
        assertThatThrownBy(() -> between(late)).isInstanceOf(InvalidFieldException.class);
        assertThatThrownBy(() -> between(half)).isInstanceOf(InvalidFieldException.class);
    }

    @Test
    void theBoundaryHoursAreAccepted() {
        var desired = new java.util.ArrayList<>(BASE);
        desired.add(cell(DayOfWeek.SATURDAY, 9));
        desired.add(cell(DayOfWeek.SATURDAY, 22));

        assertThat(between(desired)).hasSize(2);
    }
}
