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
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyInt;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

class CopyFieldWeekServiceTest {

    private static final UUID SEASON = UUID.randomUUID();

    private final FieldRepository fields = mock(FieldRepository.class);
    private final FieldWeekSlotRepository slots = mock(FieldWeekSlotRepository.class);
    private final WeeklyAvailabilityPolicy policy = mock(WeeklyAvailabilityPolicy.class);
    private final CopyFieldWeekService service = new CopyFieldWeekService(fields, slots, policy);

    private Field field() {
        OffsetDateTime now = OffsetDateTime.now();
        return new Field(UUID.randomUUID(), UUID.randomUUID(), "Campo", FieldStatus.ACTIVE,
                Set.of(DayOfWeek.MONDAY), Set.of(LocalTime.of(18, 0)), now, now);
    }

    @Test
    void copiesTheOverridesOfTheSourceWeekToEveryTargetWeek() {
        Field withOverride = field();
        Field withoutOverride = field();
        when(fields.findEnabledForWeek(SEASON, 1)).thenReturn(List.of(withOverride, withoutOverride));
        when(slots.findBySeasonAndWeek(SEASON, 1)).thenReturn(List.of(
                new FieldWeekSlot(SEASON, 1, withOverride.getId(), DayOfWeek.MONDAY, LocalTime.of(18, 0), false)));

        int weeks = service.copy(SEASON, 1, List.of(2, 3), null);

        assertThat(weeks).isEqualTo(2);
        @SuppressWarnings("unchecked")
        ArgumentCaptor<Collection<FieldWeekSlot>> copied = ArgumentCaptor.forClass(Collection.class);
        verify(slots).replaceForField(eq(SEASON), eq(3), eq(withOverride.getId()), copied.capture());
        assertThat(copied.getValue()).hasSize(1).allMatch(slot -> slot.weekNumber() == 3 && !slot.open());
        verify(slots).replaceForField(SEASON, 2, withoutOverride.getId(), List.of());
        verify(policy).lockAndValidateWrite(SEASON, 2, List.of());
        verify(policy).lockAndValidateWrite(SEASON, 3, List.of());
    }

    @Test
    void theSourceWeekCannotBeATarget() {
        assertThatThrownBy(() -> service.copy(SEASON, 1, List.of(1, 2), null))
                .isInstanceOf(InvalidFieldException.class);
        verify(slots, never()).replaceForField(any(), anyInt(), any(), any());
    }

    @Test
    void targetWeeksMustBeUniqueAndNotEmpty() {
        assertThatThrownBy(() -> service.copy(SEASON, 1, List.of(2, 2), null))
                .isInstanceOf(InvalidFieldException.class);
        assertThatThrownBy(() -> service.copy(SEASON, 1, List.of(), null))
                .isInstanceOf(InvalidFieldException.class);
    }
}
