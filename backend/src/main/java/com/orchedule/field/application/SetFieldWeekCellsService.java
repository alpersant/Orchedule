package com.orchedule.field.application;

import com.orchedule.field.application.exception.InvalidFieldException;
import com.orchedule.field.application.port.WeeklyAvailabilityPolicy;
import com.orchedule.field.domain.Field;
import com.orchedule.field.domain.FieldRepository;
import com.orchedule.field.domain.FieldValidator;
import com.orchedule.field.domain.FieldWeekCalendar;
import com.orchedule.field.domain.FieldWeekOverrides;
import com.orchedule.field.domain.FieldWeekSlot;
import com.orchedule.field.domain.FieldWeekSlotRepository;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.Collection;
import java.util.List;
import java.util.UUID;

/**
 * Sets the cells one field offers in one season week. The caller sends the cells the field should end up with;
 * only the differences from the field's base opening are stored.
 */
@Service
public class SetFieldWeekCellsService {

    private final FieldRepository fieldRepository;
    private final FieldWeekSlotRepository weekSlotRepository;
    private final WeeklyAvailabilityPolicy policy;

    public SetFieldWeekCellsService(FieldRepository fieldRepository,
                                    FieldWeekSlotRepository weekSlotRepository,
                                    WeeklyAvailabilityPolicy policy) {
        this.fieldRepository = fieldRepository;
        this.weekSlotRepository = weekSlotRepository;
        this.policy = policy;
    }

    @Transactional
    @PreAuthorize("hasAnyRole('ADMIN', 'ORGANIZER')")
    public FieldWeekView set(UUID seasonId,
                             int weekNumber,
                             UUID fieldId,
                             Collection<FieldWeekCalendar.Cell> desired) {
        FieldValidator.validateWeekNumber(weekNumber);
        policy.lockAndValidateWrite(seasonId, weekNumber, List.of(fieldId));

        Field field = fieldRepository.findEnabledForWeek(seasonId, weekNumber).stream()
                .filter(candidate -> candidate.getId().equals(fieldId))
                .findFirst()
                .orElseThrow(() -> new InvalidFieldException(
                        "The field is not enabled for week " + weekNumber + " of this season"));

        List<FieldWeekSlot> overrides = FieldWeekOverrides.between(
                seasonId, weekNumber, fieldId, field.getOpenDays(), field.getOpenHours(), desired);
        weekSlotRepository.replaceForField(seasonId, weekNumber, fieldId, overrides);

        return new FieldWeekView(field,
                FieldWeekCalendar.effectiveCells(field.getOpenDays(), field.getOpenHours(), overrides),
                overrides);
    }
}
