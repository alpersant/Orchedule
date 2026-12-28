package com.orchedule.field.api.dto;

import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotEmpty;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;

import java.util.List;
import java.util.UUID;

/** Copies the per-week cells of {@code sourceWeek} to every week in {@code targetWeeks}. */
public record CopyFieldWeekRequest(
        @NotNull UUID seasonId,
        @NotNull @Min(1) @Max(60) Integer sourceWeek,
        @NotEmpty @Size(max = 60) List<@NotNull @Min(1) @Max(60) Integer> targetWeeks,
        @Size(max = 500) List<@NotNull UUID> fieldIds
) {}
