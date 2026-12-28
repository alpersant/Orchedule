package com.orchedule.field.application;

import com.orchedule.field.application.exception.InvalidFieldException;
import com.orchedule.field.application.port.WeeklyAvailabilityPolicy;
import com.orchedule.field.domain.Field;
import com.orchedule.field.domain.FieldRepository;
import com.orchedule.field.domain.FieldStatus;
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
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

class ApplyFieldWeekPatternServiceTest {

    private static final UUID SEASON = UUID.randomUUID();
    private static final int WEEK = 2;

    private final FieldRepository fields = mock(FieldRepository.class);
    private final FieldWeekSlotRepository slots = mock(FieldWeekSlotRepository.class);
    private final WeeklyAvailabilityPolicy policy = mock(WeeklyAvailabilityPolicy.class);
    private final ApplyFieldWeekPatternService service = new ApplyFieldWeekPatternService(fields, slots, policy);

    private Field field() {
        OffsetDateTime now = OffsetDateTime.now();
        return new Field(UUID.randomUUID(), UUID.randomUUID(), "Campo", FieldStatus.ACTIVE,
                Set.of(DayOfWeek.MONDAY, DayOfWeek.TUESDAY), Set.of(LocalTime.of(18, 0)), now, now);
    }

    @Test
    void theTargetFieldOffersTheSameCellsAsTheSource() {
        Field from = field();
        Field to = field();
        when(fields.findEnabledForWeek(SEASON, WEEK)).thenReturn(List.of(from, to));
        when(slots.findBySeasonAndWeek(SEASON, WEEK)).thenReturn(List.of(
                new FieldWeekSlot(SEASON, WEEK, from.getId(), DayOfWeek.TUESDAY, LocalTime.of(18, 0), false)));

        var views = service.apply(SEASON, WEEK, from.getId(), List.of(to.getId()));

        assertThat(views).hasSize(1);
        assertThat(views.getFirst().openCells()).hasSize(1);
        @SuppressWarnings("unchecked")
        ArgumentCaptor<Collection<FieldWeekSlot>> stored = ArgumentCaptor.forClass(Collection.class);
        verify(slots).replaceForField(eq(SEASON), eq(WEEK), eq(to.getId()), stored.capture());
        assertThat(stored.getValue()).hasSize(1)
                .allMatch(slot -> slot.day() == DayOfWeek.TUESDAY && !slot.open());
    }

    @Test
    void theSourceCannotBeATarget() {
        Field from = field();

        assertThatThrownBy(() -> service.apply(SEASON, WEEK, from.getId(), List.of(from.getId())))
                .isInstanceOf(InvalidFieldException.class);
    }

    @Test
    void aTargetNotEnabledForTheWeekIsRefused() {
        Field from = field();
        Field other = field();
        when(fields.findEnabledForWeek(SEASON, WEEK)).thenReturn(List.of(from));

        assertThatThrownBy(() -> service.apply(SEASON, WEEK, from.getId(), List.of(other.getId())))
                .isInstanceOf(InvalidFieldException.class);
    }
}
