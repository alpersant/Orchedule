package com.orchedule.standings.api;

import com.orchedule.standings.application.SportProfileService;
import com.orchedule.standings.domain.ResultFormat;
import com.orchedule.standings.domain.ScoringRules;
import com.orchedule.standings.domain.SportProfile;
import com.orchedule.standings.domain.TieBreaker;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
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
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.server.ResponseStatusException;

import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.UUID;

/** Sport profiles and the profile each competition uses. */
@RestController
@RequestMapping("/api/v1")
public class SportProfileController {

    public record RulesBody(
            @Min(-100) @Max(100) int winPoints,
            @Min(-100) @Max(100) int drawPoints,
            @Min(-100) @Max(100) int lossPoints,
            @Min(-100) @Max(100) Integer forfeitLossPoints,
            boolean allowDraws,
            @NotNull @Size(max = 8) List<String> tieBreakers) {
    }

    public record FormatBody(boolean scoreFromParts, @Min(0) @Max(9) int partsToWin) {
    }

    public record ProfileBody(
            @NotBlank @Size(max = 80) String name,
            @Size(max = 30) String scoreLabel,
            @NotNull @Valid RulesBody rules,
            @Valid FormatBody format) {
    }

    public record AssignBody(@NotNull UUID profileId) {
    }

    public record ProfileResponse(UUID id, String name, boolean preset, String scoreLabel, RulesBody rules,
                                  FormatBody format) {
    }

    private final SportProfileService service;

    public SportProfileController(SportProfileService service) {
        this.service = service;
    }

    @GetMapping("/sport-profiles")
    public List<ProfileResponse> list() {
        return service.list().stream().map(SportProfileController::response).toList();
    }

    @GetMapping("/sport-profiles/{id}")
    public ProfileResponse get(@PathVariable UUID id) {
        return response(service.get(id));
    }

    @PostMapping("/sport-profiles")
    public ResponseEntity<ProfileResponse> create(@Valid @RequestBody ProfileBody body) {
        SportProfile created = service.create(body.name(), body.scoreLabel(), rules(body.rules()), format(body.format()));
        return ResponseEntity.status(HttpStatus.CREATED).body(response(created));
    }

    @PutMapping("/sport-profiles/{id}")
    public ProfileResponse update(@PathVariable UUID id, @Valid @RequestBody ProfileBody body) {
        return response(service.update(id, body.name(), body.scoreLabel(), rules(body.rules()), format(body.format())));
    }

    @DeleteMapping("/sport-profiles/{id}")
    public ResponseEntity<Void> delete(@PathVariable UUID id) {
        service.delete(id);
        return ResponseEntity.noContent().build();
    }

    @GetMapping("/competitions/{competitionId}/sport-profile")
    public ResponseEntity<ProfileResponse> forCompetition(@PathVariable UUID competitionId) {
        return service.forCompetition(competitionId)
                .map(profile -> ResponseEntity.ok(response(profile)))
                .orElseGet(() -> ResponseEntity.noContent().build());
    }

    @PutMapping("/competitions/{competitionId}/sport-profile")
    public ProfileResponse assign(@PathVariable UUID competitionId, @Valid @RequestBody AssignBody body) {
        return response(service.assign(competitionId, body.profileId()));
    }

    @DeleteMapping("/competitions/{competitionId}/sport-profile")
    public ResponseEntity<Void> unassign(@PathVariable UUID competitionId) {
        service.unassign(competitionId);
        return ResponseEntity.noContent().build();
    }

    private static ScoringRules rules(RulesBody body) {
        List<TieBreaker> breakers = new ArrayList<>();
        for (String name : body.tieBreakers()) {
            try {
                breakers.add(TieBreaker.valueOf(Objects.toString(name, "").trim().toUpperCase()));
            } catch (IllegalArgumentException e) {
                throw new ResponseStatusException(HttpStatus.BAD_REQUEST,
                        "Criterio de desempate no válido: " + name);
            }
        }
        int forfeit = body.forfeitLossPoints() == null ? body.lossPoints() : body.forfeitLossPoints();
        return new ScoringRules(body.winPoints(), body.drawPoints(), body.lossPoints(), forfeit, body.allowDraws(),
                breakers);
    }

    private static ResultFormat format(FormatBody body) {
        return body == null ? ResultFormat.SINGLE_SCORE : new ResultFormat(body.scoreFromParts(), body.partsToWin());
    }

    private static ProfileResponse response(SportProfile profile) {
        ScoringRules rules = profile.rules();
        return new ProfileResponse(profile.id(), profile.name(), profile.preset(), profile.scoreLabel(),
                new RulesBody(rules.winPoints(), rules.drawPoints(), rules.lossPoints(), rules.forfeitLossPoints(),
                        rules.allowDraws(),
                        rules.tieBreakers().stream().map(Enum::name).toList()),
                new FormatBody(profile.format().scoreFromParts(), profile.format().partsToWin()));
    }

    @ExceptionHandler(ResponseStatusException.class)
    public ResponseEntity<Map<String, String>> status(ResponseStatusException e) {
        return ResponseEntity.status(e.getStatusCode())
                .body(Map.of("message", Objects.toString(e.getReason(), "No se pudo completar la operación")));
    }

    @ExceptionHandler(IllegalArgumentException.class)
    public ResponseEntity<Map<String, String>> invalid(IllegalArgumentException e) {
        return ResponseEntity.badRequest().body(Map.of("message", Objects.toString(e.getMessage(), "Datos no válidos")));
    }
}
