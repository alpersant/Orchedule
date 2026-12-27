package com.orchedule.field.domain;

import java.util.Collection;
import java.util.List;
import java.util.UUID;

/** Per-week, per-cell overrides of the opening of the fields. */
public interface FieldWeekSlotRepository {

    /** Every override of every field in the week. */
    List<FieldWeekSlot> findBySeasonAndWeek(UUID seasonId, int weekNumber);

    /** Replaces all the overrides of one field in one week with {@code slots}. An empty collection clears them. */
    void replaceForField(UUID seasonId, int weekNumber, UUID fieldId, Collection<FieldWeekSlot> slots);

    /** Removes every override of the week, so all fields follow their base opening again. */
    void deleteForWeek(UUID seasonId, int weekNumber);
}
