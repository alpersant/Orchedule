package com.orchedule.scheduling.planning.optimize;

import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.server.ResponseStatusException;

import java.util.Map;
import java.util.Objects;
import java.util.UUID;

/** Season-wide optimization. It is a preview unless {@code dryRun=false} is sent. */
@RestController
@RequestMapping("/api/v1/planning/seasons/{seasonId}")
public class SeasonOptimizationController {

    private final SeasonOptimizationService service;

    public SeasonOptimizationController(SeasonOptimizationService service) {
        this.service = service;
    }

    @PostMapping("/optimize")
    @PreAuthorize("hasAnyRole('ADMIN','ORGANIZER')")
    public SeasonOptimizationService.Report optimize(
            @PathVariable("seasonId") UUID seasonId,
            @RequestParam(name = "dryRun", defaultValue = "true") boolean dryRun) {
        return service.optimize(seasonId, !dryRun);
    }

    @ExceptionHandler(ResponseStatusException.class)
    public ResponseEntity<Map<String, String>> status(ResponseStatusException e) {
        return ResponseEntity.status(e.getStatusCode())
                .body(Map.of("message", Objects.toString(e.getBody().getDetail(), "No se pudo completar la operación")));
    }

    @ExceptionHandler(IllegalArgumentException.class)
    public ResponseEntity<Map<String, String>> invalid(IllegalArgumentException e) {
        return ResponseEntity.unprocessableContent()
                .body(Map.of("message", Objects.toString(e.getMessage(), "Datos inválidos")));
    }
}
