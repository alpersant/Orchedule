package com.orchedule.field.application;

import com.orchedule.field.application.exception.InvalidFieldException;
import com.orchedule.field.application.port.WeeklyAvailabilityPolicy;
import com.orchedule.field.domain.Field;
import com.orchedule.field.domain.FieldValidator;
import com.orchedule.field.domain.FieldRepository;
import com.orchedule.field.domain.FieldWeekCalendar;
import com.orchedule.field.domain.FieldWeekOverrides;
import com.orchedule.field.domain.FieldWeekSlot;
import com.orchedule.field.domain.FieldWeekSlotRepository;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.ArrayList;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.function.Function;
import java.util.stream.Collectors;

/** Gives other fields the same cells one field offers in a week, all or nothing. */
@Service
public class ApplyFieldWeekPatternService {

    private static final int MAX_TARGET_FIELDS = 500;

    private final FieldRepository fieldRepository;
    private final FieldWeekSlotRepository weekSlotRepository;
    private final WeeklyAvailabilityPolicy policy;

    public ApplyFieldWeekPatternService(FieldRepository fieldRepository,
                                        FieldWeekSlotRepository weekSlotRepository,
                                        WeeklyAvailabilityPolicy policy) {
        this.fieldRepository = fieldRepository;
        this.weekSlotRepository = weekSlotRepository;
        this.policy = policy;
    }

    @Transactional
    @PreAuthorize("hasAnyRole('ADMIN', 'ORGANIZER')")
    public List<FieldWeekView> apply(UUID seasonId, int weekNumber, UUID fromFieldId, List<UUID> toFieldIds) {
        FieldValidator.validateWeekNumber(weekNumber);
        validateTargets(fromFieldId, toFieldIds);

        List<UUID> involved = new ArrayList<>();
        involved.add(fromFieldId);
        involved.addAll(toFieldIds);
        policy.lockAndValidateWrite(seasonId, weekNumber, involved);

        Map<UUID, Field> enabled = fieldRepository.findEnabledForWeek(seasonId, weekNumber).stream()
                .collect(Collectors.toMap(Field::getId, Function.identity()));
        Field from = enabled.get(fromFieldId);
        if (from == null) {
            throw new InvalidFieldException("The source field is not enabled for week " + weekNumber);
        }

        List<FieldWeekSlot> fromOverrides = weekSlotRepository.findBySeasonAndWeek(seasonId, weekNumber).stream()
                .filter(slot -> slot.fieldId().equals(fromFieldId))
                .toList();
        List<FieldWeekCalendar.Cell> pattern =
                FieldWeekCalendar.effectiveCells(from.getOpenDays(), from.getOpenHours(), fromOverrides);

        List<FieldWeekView> result = new ArrayList<>();
        for (UUID toId : toFieldIds) {
            Field target = enabled.get(toId);
            if (target == null) {
                throw new InvalidFieldException("A target field is not enabled for week " + weekNumber);
            }
            List<FieldWeekSlot> overrides = FieldWeekOverrides.between(
                    seasonId, weekNumber, toId, target.getOpenDays(), target.getOpenHours(), pattern);
            weekSlotRepository.replaceForField(seasonId, weekNumber, toId, overrides);
            result.add(new FieldWeekView(target,
                    FieldWeekCalendar.effectiveCells(target.getOpenDays(), target.getOpenHours(), overrides),
                    overrides));
        }
        return result;
    }

    private void validateTargets(UUID fromFieldId, List<UUID> toFieldIds) {
        if (fromFieldId == null || toFieldIds == null || toFieldIds.isEmpty() || toFieldIds.size() > MAX_TARGET_FIELDS) {
            throw new InvalidFieldException("A source field and at least one target field are required");
        }
        if (toFieldIds.stream().anyMatch(java.util.Objects::isNull) || new HashSet<>(toFieldIds).size() != toFieldIds.size()) {
            throw new InvalidFieldException("Target fields must be unique");
        }
        if (toFieldIds.contains(fromFieldId)) {
            throw new InvalidFieldException("The source field cannot also be a target field");
        }
    }
}
