package com.orchedule.field.application;

import com.orchedule.field.application.exception.InvalidFieldException;
import com.orchedule.field.application.port.WeeklyAvailabilityPolicy;
import com.orchedule.field.domain.Field;
import com.orchedule.field.domain.FieldRepository;
import com.orchedule.field.domain.FieldStatus;
import com.orchedule.field.domain.FieldWeekCalendar;
import com.orchedule.field.domain.FieldWeekSlot;
import com.orchedule.field.domain.FieldWeekSlotRepository;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;

import java.time.DayOfWeek;
import java.time.LocalTime;
import java.time.OffsetDateTime;
import java.util.Collection;
import java.util.List;
import java.util.Set;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

class SetFieldWeekCellsServiceTest {

    private static final UUID SEASON = UUID.randomUUID();
    private static final int WEEK = 4;

    private final FieldRepository fields = mock(FieldRepository.class);
    private final FieldWeekSlotRepository slots = mock(FieldWeekSlotRepository.class);
    private final WeeklyAvailabilityPolicy policy = mock(WeeklyAvailabilityPolicy.class);
    private final SetFieldWeekCellsService service = new SetFieldWeekCellsService(fields, slots, policy);

    private Field field() {
        OffsetDateTime now = OffsetDateTime.now();
        return new Field(UUID.randomUUID(), UUID.randomUUID(), "Campo 1", FieldStatus.ACTIVE,
                Set.of(DayOfWeek.MONDAY, DayOfWeek.TUESDAY), Set.of(LocalTime.of(18, 0), LocalTime.of(19, 0)), now, now);
    }

    @Test
    void storesOnlyTheDifferencesFromTheBaseOpening() {
        Field field = field();
        when(fields.findEnabledForWeek(SEASON, WEEK)).thenReturn(List.of(field));

        var view = service.set(SEASON, WEEK, field.getId(), List.of(
                new FieldWeekCalendar.Cell(DayOfWeek.MONDAY, LocalTime.of(18, 0)),
                new FieldWeekCalendar.Cell(DayOfWeek.MONDAY, LocalTime.of(19, 0))));

        @SuppressWarnings("unchecked")
        ArgumentCaptor<Collection<FieldWeekSlot>> stored = ArgumentCaptor.forClass(Collection.class);
        verify(slots).replaceForField(eq(SEASON), eq(WEEK), eq(field.getId()), stored.capture());
        assertThat(stored.getValue()).hasSize(2).allMatch(slot -> !slot.open() && slot.day() == DayOfWeek.TUESDAY);
        assertThat(view.openCells()).hasSize(2);
    }

    @Test
    void checksTheWeekIsEditableBeforeWriting() {
        Field field = field();
        when(fields.findEnabledForWeek(SEASON, WEEK)).thenReturn(List.of(field));

        service.set(SEASON, WEEK, field.getId(), List.of());

        verify(policy).lockAndValidateWrite(SEASON, WEEK, List.of(field.getId()));
    }

    @Test
    void aFieldNotEnabledForTheWeekIsRefused() {
        Field field = field();
        when(fields.findEnabledForWeek(SEASON, WEEK)).thenReturn(List.of());

        assertThatThrownBy(() -> service.set(SEASON, WEEK, field.getId(), List.of()))
                .isInstanceOf(InvalidFieldException.class);
        verify(slots, never()).replaceForField(any(), eq(WEEK), any(), any());
    }
}
