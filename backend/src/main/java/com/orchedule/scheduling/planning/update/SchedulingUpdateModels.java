package com.orchedule.scheduling.planning.update;

import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;

import java.time.LocalTime;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;

public final class SchedulingUpdateModels {

    /** Longest minimum rest accepted between two games of the same team: 14 days. */
    public static final int MAX_REST_HOURS = 336;

    /** Highest weekly game limit accepted for a team. */
    public static final int MAX_MATCHES_PER_WEEK = 7;

    private SchedulingUpdateModels() {
    }

    public record SeasonRules(
        UUID seasonId,
        int defaultMinRestHours,
        int defaultMaxMatchesPerWeek
    ) {}

    public record TeamRule(
        UUID seasonId,
        UUID teamId,
        int minRestHours,
        int maxMatchesPerWeek
    ) {}

    /** Effective rule of one participant. {@code overridden} is true when the team has its own exception. */
    public record TeamRuleEntry(
        UUID teamId,
        String teamName,
        int minRestHours,
        int maxMatchesPerWeek,
        boolean overridden
    ) {}

    /** Everything the rules screen needs in one call. */
    public record RulesOverview(
        UUID seasonId,
        int defaultMinRestHours,
        int defaultMaxMatchesPerWeek,
        boolean canManage,
        List<TeamRuleEntry> teams
    ) {
        public RulesOverview {
            teams = List.copyOf(teams);
        }
    }

    public record UpdateSeasonRulesRequest(
        @Min(value = 0, message = "El descanso mínimo debe estar entre 0 y 336 horas.")
        @Max(value = MAX_REST_HOURS, message = "El descanso mínimo debe estar entre 0 y 336 horas.")
        Integer defaultMinRestHours,

        @Min(value = 1, message = "El máximo de partidos por semana debe estar entre 1 y 7.")
        @Max(value = MAX_MATCHES_PER_WEEK, message = "El máximo de partidos por semana debe estar entre 1 y 7.")
        Integer defaultMaxMatchesPerWeek
    ) {}

    public record UpdateTeamRuleRequest(
        @Min(value = 0, message = "El descanso mínimo debe estar entre 0 y 336 horas.")
        @Max(value = MAX_REST_HOURS, message = "El descanso mínimo debe estar entre 0 y 336 horas.")
        Integer minRestHours,

        @Min(value = 1, message = "El máximo de partidos por semana debe estar entre 1 y 7.")
        @Max(value = MAX_MATCHES_PER_WEEK, message = "El máximo de partidos por semana debe estar entre 1 y 7.")
        Integer maxMatchesPerWeek
    ) {}

    public record GameConfirmation(
        UUID gameId,
        String confirmationStatus,
        OffsetDateTime confirmedAt,
        String confirmedBy
    ) {}

    public record Alternative(
        UUID id,
        UUID gameId,
        int alternativeWeek,
        String proposedDay,
        LocalTime proposedTime,
        String status,
        String reason,
        String createdBy,
        OffsetDateTime createdAt,
        String decidedBy,
        OffsetDateTime decidedAt
    ) {}

    public record CreateAlternativeRequest(
        int alternativeWeek,
        String proposedDay,
        LocalTime proposedTime,
        String reason
    ) {}

    public record HistoryEntry(
        UUID id,
        UUID seasonId,
        UUID gameId,
        String action,
        String operation,
        String result,
        String actor,
        OffsetDateTime createdAt,
        String detail
    ) {}
}
