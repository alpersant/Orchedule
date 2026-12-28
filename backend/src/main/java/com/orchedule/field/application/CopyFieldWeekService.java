package com.orchedule.field.application;

import com.orchedule.field.application.exception.FieldNotFoundException;
import com.orchedule.field.application.exception.InvalidFieldException;
import com.orchedule.field.application.port.WeeklyAvailabilityPolicy;
import com.orchedule.field.domain.Field;
import com.orchedule.field.domain.FieldRepository;
import com.orchedule.field.domain.FieldValidator;
import com.orchedule.field.domain.FieldWeekSlot;
import com.orchedule.field.domain.FieldWeekSlotRepository;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.Collection;
import java.util.HashSet;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Set;
import java.util.UUID;

/**
 * Copies the cell overrides of one week to other weeks, all or nothing. In every target week the chosen fields end
 * up exactly as in the source week, including going back to their base opening when the source has no overrides.
 */
@Service
public class CopyFieldWeekService {

    private static final int MAX_TARGET_WEEKS = 60;

    private final FieldRepository fieldRepository;
    private final FieldWeekSlotRepository weekSlotRepository;
    private final WeeklyAvailabilityPolicy policy;

    public CopyFieldWeekService(FieldRepository fieldRepository,
                                FieldWeekSlotRepository weekSlotRepository,
                                WeeklyAvailabilityPolicy policy) {
        this.fieldRepository = fieldRepository;
        this.weekSlotRepository = weekSlotRepository;
        this.policy = policy;
    }

    /**
     * @param fieldIds fields to copy; null or empty means every field enabled in the source week
     * @return the number of weeks updated
     */
    @Transactional
    @PreAuthorize("hasAnyRole('ADMIN', 'ORGANIZER')")
    public int copy(UUID seasonId, int sourceWeek, List<Integer> targetWeeks, Collection<UUID> fieldIds) {
        FieldValidator.validateWeekNumber(sourceWeek);
        validateTargets(sourceWeek, targetWeeks);
        policy.validateRead(seasonId, sourceWeek);

        List<FieldWeekSlot> source = weekSlotRepository.findBySeasonAndWeek(seasonId, sourceWeek);
        Set<UUID> scope = scopeOf(seasonId, sourceWeek, fieldIds, source);

        for (int targetWeek : targetWeeks) {
            policy.lockAndValidateWrite(seasonId, targetWeek, List.of());
            for (UUID fieldId : scope) {
                List<FieldWeekSlot> copied = source.stream()
                        .filter(slot -> slot.fieldId().equals(fieldId))
                        .map(slot -> new FieldWeekSlot(
                                seasonId, targetWeek, fieldId, slot.day(), slot.hour(), slot.open()))
                        .toList();
                weekSlotRepository.replaceForField(seasonId, targetWeek, fieldId, copied);
            }
        }
        return targetWeeks.size();
    }

    private void validateTargets(int sourceWeek, List<Integer> targetWeeks) {
        if (targetWeeks == null || targetWeeks.isEmpty() || targetWeeks.size() > MAX_TARGET_WEEKS) {
            throw new InvalidFieldException("At least one target week is required");
        }
        if (new HashSet<>(targetWeeks).size() != targetWeeks.size()) {
            throw new InvalidFieldException("Target weeks must not contain duplicates");
        }
        for (Integer week : targetWeeks) {
            if (week == null) {
                throw new InvalidFieldException("Target week is required");
            }
            FieldValidator.validateWeekNumber(week);
            if (week == sourceWeek) {
                throw new InvalidFieldException("The source week cannot also be a target week");
            }
        }
    }

    private Set<UUID> scopeOf(UUID seasonId, int sourceWeek, Collection<UUID> fieldIds, List<FieldWeekSlot> source) {
        Set<UUID> scope = new LinkedHashSet<>();
        if (fieldIds == null || fieldIds.isEmpty()) {
            fieldRepository.findEnabledForWeek(seasonId, sourceWeek).forEach(field -> scope.add(field.getId()));
            source.forEach(slot -> scope.add(slot.fieldId()));
            return scope;
        }
        for (UUID fieldId : fieldIds) {
            Field field = fieldRepository.findById(fieldId).orElseThrow(() -> new FieldNotFoundException(fieldId));
            scope.add(field.getId());
        }
        return scope;
    }
}
