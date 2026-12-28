package com.orchedule.field.api.dto;

import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotEmpty;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;

import java.util.List;
import java.util.UUID;

/** Gives the fields in {@code toFieldIds} the cells {@code fromFieldId} offers in the week. */
public record ApplyFieldWeekPatternRequest(
        @NotNull UUID seasonId,
        @NotNull @Min(1) @Max(60) Integer weekNumber,
        @NotNull UUID fromFieldId,
        @NotEmpty @Size(max = 500) List<@NotNull UUID> toFieldIds
) {}
