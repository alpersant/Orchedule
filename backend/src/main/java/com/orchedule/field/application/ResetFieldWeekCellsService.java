package com.orchedule.field.application;

import com.orchedule.field.application.port.WeeklyAvailabilityPolicy;
import com.orchedule.field.domain.FieldValidator;
import com.orchedule.field.domain.FieldWeekSlotRepository;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;
import java.util.UUID;

/** Returns one field, or every field, to its base opening for a season week. */
@Service
public class ResetFieldWeekCellsService {

    private final FieldWeekSlotRepository weekSlotRepository;
    private final WeeklyAvailabilityPolicy policy;

    public ResetFieldWeekCellsService(FieldWeekSlotRepository weekSlotRepository, WeeklyAvailabilityPolicy policy) {
        this.weekSlotRepository = weekSlotRepository;
        this.policy = policy;
    }

    /** {@code fieldId} null resets every field of the week. */
    @Transactional
    @PreAuthorize("hasAnyRole('ADMIN', 'ORGANIZER')")
    public void reset(UUID seasonId, int weekNumber, UUID fieldId) {
        FieldValidator.validateWeekNumber(weekNumber);
        policy.lockAndValidateWrite(seasonId, weekNumber, List.of());

        if (fieldId == null) {
            weekSlotRepository.deleteForWeek(seasonId, weekNumber);
        } else {
            weekSlotRepository.replaceForField(seasonId, weekNumber, fieldId, List.of());
        }
    }
}
