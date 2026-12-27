package com.orchedule.field.api.dto;

import java.util.List;
import java.util.UUID;

/** Every enabled field of a season week with the cells it offers. */
public record FieldWeekGridResponse(UUID seasonId, int weekNumber, List<FieldWeekCellsResponse> fields) {}
