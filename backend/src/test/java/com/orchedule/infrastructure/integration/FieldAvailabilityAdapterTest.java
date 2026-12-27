package com.orchedule.infrastructure.integration;

import com.orchedule.field.domain.Field;
import com.orchedule.field.domain.FieldRepository;
import com.orchedule.field.domain.FieldStatus;
import com.orchedule.field.domain.FieldWeekSlot;
import com.orchedule.field.domain.FieldWeekSlotRepository;
import com.orchedule.field.domain.FieldWeeklyAvailabilityRepository;
import com.orchedule.scheduling.application.exception.InvalidScheduleException;
import com.orchedule.scheduling.application.port.FieldScheduleSlot;
import org.junit.jupiter.api.Test;

import java.time.DayOfWeek;
import java.time.LocalTime;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.Set;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

class FieldAvailabilityAdapterTest {

    private static final UUID COMPETITION = UUID.randomUUID();
    private static final UUID SEASON = UUID.randomUUID();
    private static final int WEEK = 3;

    private final FieldRepository fields = mock(FieldRepository.class);
    private final FieldWeekSlotRepository weekSlots = mock(FieldWeekSlotRepository.class);
    private final FieldAvailabilityAdapter adapter =
            new FieldAvailabilityAdapter(fields, mock(FieldWeeklyAvailabilityRepository.class), weekSlots);

    private Field field(Set<DayOfWeek> days, Set<LocalTime> hours) {
        OffsetDateTime now = OffsetDateTime.now();
        return new Field(UUID.randomUUID(), UUID.randomUUID(), "Campo", FieldStatus.ACTIVE, days, hours, now, now);
    }

    @Test
    void withoutOverridesEachFieldOffersItsBaseOpening() {
        Field field = field(Set.of(DayOfWeek.MONDAY, DayOfWeek.TUESDAY), Set.of(LocalTime.of(18, 0), LocalTime.of(19, 0)));
        when(fields.findEnabledForWeek(SEASON, WEEK)).thenReturn(List.of(field));
        when(weekSlots.findBySeasonAndWeek(SEASON, WEEK)).thenReturn(List.of());

        var slots = adapter.getSchedulingContext(COMPETITION, SEASON, WEEK).slots();

        assertThat(slots).hasSize(4);
    }

    @Test
    void theWeekCanCloseAndOpenCellsOfAField() {
        Field field = field(Set.of(DayOfWeek.MONDAY), Set.of(LocalTime.of(18, 0), LocalTime.of(19, 0)));
        when(fields.findEnabledForWeek(SEASON, WEEK)).thenReturn(List.of(field));
        when(weekSlots.findBySeasonAndWeek(SEASON, WEEK)).thenReturn(List.of(
                new FieldWeekSlot(SEASON, WEEK, field.getId(), DayOfWeek.MONDAY, LocalTime.of(18, 0), false),
                new FieldWeekSlot(SEASON, WEEK, field.getId(), DayOfWeek.SATURDAY, LocalTime.of(10, 0), true)));

        var slots = adapter.getSchedulingContext(COMPETITION, SEASON, WEEK).slots();

        assertThat(slots).containsExactlyInAnyOrder(
                new FieldScheduleSlot(field.getId(), DayOfWeek.MONDAY, LocalTime.of(19, 0)),
                new FieldScheduleSlot(field.getId(), DayOfWeek.SATURDAY, LocalTime.of(10, 0)));
    }

    @Test
    void overridesOfOneFieldDoNotTouchAnother() {
        Field first = field(Set.of(DayOfWeek.MONDAY), Set.of(LocalTime.of(18, 0)));
        Field second = field(Set.of(DayOfWeek.MONDAY), Set.of(LocalTime.of(18, 0)));
        when(fields.findEnabledForWeek(SEASON, WEEK)).thenReturn(List.of(first, second));
        when(weekSlots.findBySeasonAndWeek(SEASON, WEEK)).thenReturn(List.of(
                new FieldWeekSlot(SEASON, WEEK, first.getId(), DayOfWeek.MONDAY, LocalTime.of(18, 0), false)));

        var slots = adapter.getSchedulingContext(COMPETITION, SEASON, WEEK).slots();

        assertThat(slots).containsExactly(new FieldScheduleSlot(second.getId(), DayOfWeek.MONDAY, LocalTime.of(18, 0)));
    }

    @Test
    void aWeekWithEveryCellClosedCannotBeScheduled() {
        Field field = field(Set.of(DayOfWeek.MONDAY), Set.of(LocalTime.of(18, 0)));
        when(fields.findEnabledForWeek(SEASON, WEEK)).thenReturn(List.of(field));
        when(weekSlots.findBySeasonAndWeek(SEASON, WEEK)).thenReturn(List.of(
                new FieldWeekSlot(SEASON, WEEK, field.getId(), DayOfWeek.MONDAY, LocalTime.of(18, 0), false)));

        assertThatThrownBy(() -> adapter.getSchedulingContext(COMPETITION, SEASON, WEEK))
                .isInstanceOf(InvalidScheduleException.class);
    }
}
