package com.orchedule.field.application;

import com.orchedule.field.application.port.WeeklyAvailabilityPolicy;
import com.orchedule.field.domain.Field;
import com.orchedule.field.domain.FieldRepository;
import com.orchedule.field.domain.FieldWeekCalendar;
import com.orchedule.field.domain.FieldWeekSlot;
import com.orchedule.field.domain.FieldWeekSlotRepository;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.stream.Collectors;

/** The cells each enabled field offers in a season week. */
@Service
@Transactional(readOnly = true)
public class GetFieldWeekGridService {

    private final FieldRepository fieldRepository;
    private final FieldWeekSlotRepository weekSlotRepository;
    private final WeeklyAvailabilityPolicy policy;

    public GetFieldWeekGridService(FieldRepository fieldRepository,
                                   FieldWeekSlotRepository weekSlotRepository,
                                   WeeklyAvailabilityPolicy policy) {
        this.fieldRepository = fieldRepository;
        this.weekSlotRepository = weekSlotRepository;
        this.policy = policy;
    }

    @PreAuthorize("isAuthenticated()")
    public List<FieldWeekView> getForWeek(UUID seasonId, int weekNumber) {
        policy.validateRead(seasonId, weekNumber);

        List<Field> fields = fieldRepository.findEnabledForWeek(seasonId, weekNumber);
        Map<UUID, List<FieldWeekSlot>> overrides = weekSlotRepository
                .findBySeasonAndWeek(seasonId, weekNumber).stream()
                .collect(Collectors.groupingBy(FieldWeekSlot::fieldId));

        return fields.stream()
                .map(field -> {
                    List<FieldWeekSlot> own = overrides.getOrDefault(field.getId(), List.of());
                    return new FieldWeekView(field,
                            FieldWeekCalendar.effectiveCells(field.getOpenDays(), field.getOpenHours(), own),
                            own);
                })
                .toList();
    }
}
