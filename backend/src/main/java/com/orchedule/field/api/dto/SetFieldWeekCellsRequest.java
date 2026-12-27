package com.orchedule.field.api.dto;

import jakarta.validation.Valid;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;

import java.util.List;
import java.util.UUID;

/** The cells one field should offer in one week. An empty list closes the field for the whole week. */
public record SetFieldWeekCellsRequest(
        @NotNull UUID seasonId,
        @NotNull @Min(1) @Max(60) Integer weekNumber,
        @NotNull UUID fieldId,
        @NotNull @Size(max = 336) List<@NotNull @Valid FieldCellDto> openCells
) {}
