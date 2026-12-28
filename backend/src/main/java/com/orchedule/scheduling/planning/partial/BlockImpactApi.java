package com.orchedule.scheduling.planning.partial;

import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.jdbc.core.namedparam.NamedParameterJdbcTemplate;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.server.ResponseStatusException;

import java.sql.Timestamp;
import java.time.Instant;
import java.time.OffsetDateTime;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.UUID;

/**
 * Which games already placed would fall inside a block that is about to be saved. It only reads: the games are not
 * moved, so the organizer can decide before saving and regenerate the rounds afterwards.
 */
@RestController
@RequestMapping("/api/v1/availability/impact")
public class BlockImpactApi {

    /** Upper bound of games returned by each source, so a very long block cannot produce a huge answer. */
    static final int LIMIT = 200;

    /** Minutes assumed for a game of the legacy planner, which stores no duration. */
    static final int LEGACY_MINUTES = 240;

    private static final String FIXTURE_SQL = """
            SELECT g.id, h.name AS home_name, a.name AS away_name, g.scheduled_at,
                   r.round_number, r.status, s.id AS season_id, s.name AS season_name,
                   f.name AS field_name, v.name AS venue_name
            FROM fixture_game g
            JOIN fixture_round r ON r.id=g.round_id
            JOIN fixture_plan p ON p.season_id=r.season_id
            JOIN season s ON s.id=r.season_id
            JOIN team h ON h.id=g.home_team_id
            JOIN team a ON a.id=g.away_team_id
            LEFT JOIN field f ON f.id=g.field_id
            LEFT JOIN venue v ON v.id=f.venue_id
            WHERE r.status IN ('DRAFT','CONFIRMED') AND g.scheduled_at IS NOT NULL
              AND g.scheduled_at<:to
              AND g.scheduled_at + p.duration_minutes * INTERVAL '1 minute'>:from
              AND %s
            ORDER BY g.scheduled_at
            LIMIT %d
            """;

    private static final String LEGACY_SQL = """
            SELECT m.id, h.name AS home_name, a.name AS away_name, m.scheduled_at,
                   NULL::int AS round_number, 'LEGACY' AS status, s.id AS season_id, s.name AS season_name,
                   NULL::text AS field_name, v.name AS venue_name
            FROM match_game m
            JOIN team h ON h.id=m.home_team_id
            JOIN team a ON a.id=m.away_team_id
            LEFT JOIN venue v ON v.id=m.venue_id
            LEFT JOIN season s ON s.id=m.season_id
            WHERE m.active AND m.status<>'CANCELLED'
              AND NOT EXISTS(SELECT 1 FROM fixture_game fg WHERE fg.id=m.id)
              AND m.scheduled_at<:to
              AND m.scheduled_at + INTERVAL '%d minutes'>:from
              AND %s
            ORDER BY m.scheduled_at
            LIMIT %d
            """;

    private final NamedParameterJdbcTemplate db;

    public BlockImpactApi(NamedParameterJdbcTemplate db) {
        this.db = db;
    }

    public record AffectedGame(UUID gameId, String home, String away, Instant at, Integer roundNumber,
                               String status, UUID seasonId, String seasonName, String field, String venue) {
    }

    @GetMapping
    @PreAuthorize("hasAnyRole('ADMIN','ORGANIZER')")
    @Transactional(readOnly = true, timeout = 5)
    public List<AffectedGame> affected(
            @RequestParam String scope,
            @RequestParam UUID referenceId,
            @RequestParam @DateTimeFormat(iso = DateTimeFormat.ISO.DATE_TIME) OffsetDateTime startAt,
            @RequestParam @DateTimeFormat(iso = DateTimeFormat.ISO.DATE_TIME) OffsetDateTime endAt) {

        boolean team = parseScope(scope);
        if (!endAt.isAfter(startAt)) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "El fin debe ser posterior al inicio.");
        }

        Map<String, Object> parameters = Map.of(
                "ref", referenceId,
                "from", Timestamp.from(startAt.toInstant()),
                "to", Timestamp.from(endAt.toInstant()));

        String fixtureClause = team ? "(g.home_team_id=:ref OR g.away_team_id=:ref)" : "f.venue_id=:ref";
        String legacyClause = team ? "(m.home_team_id=:ref OR m.away_team_id=:ref)" : "m.venue_id=:ref";

        List<AffectedGame> result = new ArrayList<>();
        db.queryForList(FIXTURE_SQL.formatted(fixtureClause, LIMIT), parameters)
                .forEach(row -> result.add(map(row)));
        db.queryForList(LEGACY_SQL.formatted(LEGACY_MINUTES, legacyClause, LIMIT), parameters)
                .forEach(row -> result.add(map(row)));

        result.sort(Comparator.comparing(AffectedGame::at));
        return result;
    }

    private static boolean parseScope(String scope) {
        return switch (scope == null ? "" : scope.trim().toUpperCase()) {
            case "TEAM" -> true;
            case "VENUE" -> false;
            default -> throw new ResponseStatusException(HttpStatus.BAD_REQUEST,
                    "El tipo debe ser TEAM o VENUE.");
        };
    }

    private static AffectedGame map(Map<String, Object> row) {
        Object round = row.get("round_number");

        return new AffectedGame(
                (UUID) row.get("id"),
                Objects.toString(row.get("home_name"), ""),
                Objects.toString(row.get("away_name"), ""),
                PartialPlanningRepository.instant(row.get("scheduled_at")),
                round instanceof Number number ? number.intValue() : null,
                Objects.toString(row.get("status"), ""),
                (UUID) row.get("season_id"),
                (String) row.get("season_name"),
                (String) row.get("field_name"),
                (String) row.get("venue_name"));
    }

    @ExceptionHandler(ResponseStatusException.class)
    public ResponseEntity<Map<String, String>> status(ResponseStatusException e) {
        return ResponseEntity.status(e.getStatusCode())
                .body(Map.of("message", Objects.toString(e.getReason(), "No se pudo completar la operación")));
    }
}
