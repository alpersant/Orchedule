package com.orchedule.infrastructure.integration;

import com.orchedule.field.domain.Field;
import com.orchedule.field.domain.FieldRepository;
import com.orchedule.field.domain.FieldWeekCalendar;
import com.orchedule.field.domain.FieldWeekSlot;
import com.orchedule.field.domain.FieldWeekSlotRepository;
import com.orchedule.field.domain.FieldWeeklyAvailabilityRepository;
import com.orchedule.scheduling.application.exception.InvalidScheduleException;
import com.orchedule.scheduling.application.port.FieldAvailabilityPort;
import com.orchedule.scheduling.application.port.FieldScheduleSlot;
import com.orchedule.scheduling.application.port.FieldSchedulingContext;
import org.springframework.stereotype.Component;

import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.stream.Collectors;

/**
 * Builds the scheduling context from fields enabled for one season week.
 * Each field contributes its own opening day/hour cells: the base opening of the field with the cells that
 * the week closes or adds applied.
 */
@Component
public class FieldAvailabilityAdapter implements FieldAvailabilityPort {

    private final FieldRepository fieldRepository;
    private final FieldWeeklyAvailabilityRepository weeklyAvailabilityRepository;
    private final FieldWeekSlotRepository weekSlotRepository;

    public FieldAvailabilityAdapter(FieldRepository fieldRepository,
                                    FieldWeeklyAvailabilityRepository weeklyAvailabilityRepository,
                                    FieldWeekSlotRepository weekSlotRepository) {
        this.fieldRepository = fieldRepository;
        this.weeklyAvailabilityRepository = weeklyAvailabilityRepository;
        this.weekSlotRepository = weekSlotRepository;
    }

    @Override
    public FieldSchedulingContext getSchedulingContext(UUID competitionId,
                                                       UUID seasonId,
                                                       int weekNumber) {
        List<Field> activeFields = fieldRepository.findEnabledForWeek(seasonId, weekNumber);

        if (activeFields.isEmpty()) {
            throw new InvalidScheduleException(
                    "No active fields exist — cannot schedule competition " + competitionId);
        }

        List<FieldScheduleSlot> slots = new ArrayList<>();

        Map<UUID, List<FieldWeekSlot>> overrides = weekSlotRepository
                .findBySeasonAndWeek(seasonId, weekNumber).stream()
                .collect(Collectors.groupingBy(FieldWeekSlot::fieldId));

        for (Field field : activeFields) {
            var cells = FieldWeekCalendar.effectiveCells(
                    field.getOpenDays(), field.getOpenHours(), overrides.getOrDefault(field.getId(), List.of()));
            for (var cell : cells) {
                slots.add(new FieldScheduleSlot(field.getId(), cell.day(), cell.hour()));
            }
        }

        if (slots.isEmpty()) {
            throw new InvalidScheduleException(
                    "Season " + seasonId + " week " + weekNumber
                            + " has no valid field opening slots — cannot schedule");
        }

        return new FieldSchedulingContext(slots);
    }
}