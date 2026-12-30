package com.orchedule.standings.api;

import com.orchedule.standings.application.StandingsService;
import com.orchedule.standings.domain.Standing;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.server.ResponseStatusException;

import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.UUID;

/**
 * The table of a season. Read-only and for any authenticated user: it exposes only team ids and names, and
 * the figures of the table, never account data.
 */
@RestController
@RequestMapping("/api/v1/seasons/{seasonId}/standings")
public class StandingsController {

    public record RowBody(int rank, boolean tied, UUID teamId, String teamName, int played, int wins, int draws,
                          int losses, int scoreFor, int scoreAgainst, int scoreDifference, int points) {
    }

    public record StandingsResponse(UUID seasonId, UUID competitionId, String profileName, String scoreLabel,
                                    boolean drawsAllowed, int gamesTotal, int gamesWithResult, List<RowBody> rows) {
    }

    private final StandingsService service;

    public StandingsController(StandingsService service) {
        this.service = service;
    }

    @GetMapping
    public StandingsResponse read(@PathVariable UUID seasonId) {
        StandingsService.StandingsView view = service.read(seasonId);
        return new StandingsResponse(view.seasonId(), view.competitionId(), view.profile().name(),
                view.profile().scoreLabel(), view.profile().rules().allowDraws(), view.gamesTotal(),
                view.gamesWithResult(), view.rows().stream().map(StandingsController::row).toList());
    }

    private static RowBody row(Standing standing) {
        return new RowBody(standing.rank(), standing.tied(), standing.teamId(), standing.teamName(),
                standing.played(), standing.wins(), standing.draws(), standing.losses(), standing.scoreFor(),
                standing.scoreAgainst(), standing.scoreDifference(), standing.points());
    }

    @ExceptionHandler(ResponseStatusException.class)
    public ResponseEntity<Map<String, String>> status(ResponseStatusException e) {
        return ResponseEntity.status(e.getStatusCode())
                .body(Map.of("message", Objects.toString(e.getReason(), "No se pudo calcular la clasificación")));
    }
}
