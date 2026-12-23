package com.orchedule.scheduling.planning.optimize;

import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.server.ResponseStatusException;

import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.UUID;

/**
 * Background generation of a whole season. {@code POST generate} answers at once with the job (202);
 * the client then reads the job until it is finished, and finished jobs act as notifications.
 */
@RestController
@RequestMapping("/api/v1/planning")
public class SeasonGenerationApi {

    private final CalendarGenerationService jobs;

    public SeasonGenerationApi(CalendarGenerationService jobs) {
        this.jobs = jobs;
    }

    @PostMapping("/seasons/{seasonId}/generate")
    @ResponseStatus(HttpStatus.ACCEPTED)
    @PreAuthorize("hasAnyRole('ADMIN','ORGANIZER')")
    public CalendarGenerationService.Job generate(
            @PathVariable("seasonId") UUID seasonId,
            @RequestParam(name = "replaceDrafts", defaultValue = "false") boolean replaceDrafts) {
        return jobs.start(seasonId, replaceDrafts);
    }

    @GetMapping("/seasons/{seasonId}/generation-jobs/latest")
    @PreAuthorize("isAuthenticated()")
    public ResponseEntity<CalendarGenerationService.Job> latest(@PathVariable("seasonId") UUID seasonId) {
        return jobs.latest(seasonId).map(ResponseEntity::ok).orElseGet(() -> ResponseEntity.noContent().build());
    }

    @GetMapping("/generation-jobs/unseen")
    @PreAuthorize("isAuthenticated()")
    public List<CalendarGenerationService.Job> unseen() {
        return jobs.unseen();
    }

    @GetMapping("/generation-jobs/{jobId}")
    @PreAuthorize("isAuthenticated()")
    public CalendarGenerationService.Job get(@PathVariable("jobId") UUID jobId) {
        return jobs.get(jobId);
    }

    @PostMapping("/generation-jobs/{jobId}/seen")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    @PreAuthorize("isAuthenticated()")
    public void seen(@PathVariable("jobId") UUID jobId) {
        jobs.markSeen(jobId);
    }

    @ExceptionHandler(ResponseStatusException.class)
    public ResponseEntity<Map<String, String>> status(ResponseStatusException e) {
        return ResponseEntity.status(e.getStatusCode())
                .body(Map.of("message", Objects.toString(e.getBody().getDetail(), "No se pudo completar la operación")));
    }
}
