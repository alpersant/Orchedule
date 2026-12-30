package com.orchedule.standings.api;

import com.orchedule.standings.application.GameResultService;
import com.orchedule.standings.domain.Forfeit;
import com.orchedule.standings.domain.GameResult;
import com.orchedule.standings.domain.PartScore;
import com.orchedule.standings.domain.StoredResult;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.server.ResponseStatusException;

import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.UUID;

/** The result of a game of a calendar. */
@RestController
@RequestMapping("/api/v1/games/{gameId}/result")
public class GameResultController {

    public record PartBody(@Min(0) @Max(999) int home, @Min(0) @Max(999) int away) {
    }

    public record ResultBody(
            @Min(0) @Max(999) Integer homeScore,
            @Min(0) @Max(999) Integer awayScore,
            String forfeit,
            @Size(max = 15) List<@Valid PartBody> parts,
            Long version) {
    }

    public record ResultResponse(UUID gameId, int homeScore, int awayScore, String forfeit, List<PartBody> parts,
                                 long version, String updatedBy, Instant updatedAt) {
    }

    private final GameResultService service;

    public GameResultController(GameResultService service) {
        this.service = service;
    }

    @GetMapping
    public ResponseEntity<ResultResponse> get(@PathVariable UUID gameId) {
        return service.get(gameId)
                .map(stored -> ResponseEntity.ok(response(gameId, stored)))
                .orElseGet(() -> ResponseEntity.noContent().build());
    }

    @PostMapping
    public ResponseEntity<ResultResponse> record(@PathVariable UUID gameId, @Valid @RequestBody ResultBody body) {
        StoredResult stored = service.record(gameId, command(body));
        return ResponseEntity.status(HttpStatus.CREATED).body(response(gameId, stored));
    }

    @PutMapping
    public ResultResponse correct(@PathVariable UUID gameId, @Valid @RequestBody ResultBody body) {
        if (body.version() == null) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Indica la versión del resultado.");
        }
        return response(gameId, service.correct(gameId, body.version(), command(body)));
    }

    @DeleteMapping
    public ResponseEntity<Void> remove(@PathVariable UUID gameId, @RequestParam @NotNull Long version) {
        service.remove(gameId, version);
        return ResponseEntity.noContent().build();
    }

    private static GameResultService.Command command(ResultBody body) {
        Forfeit forfeit = Forfeit.NONE;
        if (body.forfeit() != null && !body.forfeit().isBlank()) {
            try {
                forfeit = Forfeit.valueOf(body.forfeit().trim().toUpperCase());
            } catch (IllegalArgumentException e) {
                throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Incomparecencia no válida.");
            }
        }
        List<PartScore> parts = body.parts() == null ? List.of()
                : body.parts().stream().map(part -> new PartScore(part.home(), part.away())).toList();
        return new GameResultService.Command(body.homeScore(), body.awayScore(), forfeit, parts);
    }

    private static ResultResponse response(UUID gameId, StoredResult stored) {
        GameResult result = stored.result();
        return new ResultResponse(gameId, result.homeScore(), result.awayScore(), result.forfeit().name(),
                result.parts().stream().map(part -> new PartBody(part.home(), part.away())).toList(),
                stored.version(), stored.updatedBy(), stored.updatedAt());
    }

    @ExceptionHandler(ResponseStatusException.class)
    public ResponseEntity<Map<String, String>> status(ResponseStatusException e) {
        return ResponseEntity.status(e.getStatusCode())
                .body(Map.of("message", Objects.toString(e.getReason(), "No se pudo completar la operación")));
    }
}
