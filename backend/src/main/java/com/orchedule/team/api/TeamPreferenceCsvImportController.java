package com.orchedule.team.api;

import com.orchedule.team.application.csv.TeamPreferenceCsvImportService;
import jakarta.servlet.http.HttpServletRequest;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.util.Map;
import java.util.UUID;

@RestController
@RequestMapping("/api/v1/competitions/{competitionId}/team-preferences/imports/csv")
@PreAuthorize("hasAnyRole('ADMIN','ORGANIZER')")
public class TeamPreferenceCsvImportController {
    private static final String TEMPLATE = String.join("\n",
            "team,restriction_type,excluded_day,excluded_hour,days_first,days_second,hours_first,hours_second",
            "Equipo Norte,EXCLUDED_HOUR,,22:00,MONDAY;TUESDAY;WEDNESDAY,THURSDAY,18:00;19:00,20:00;21:00",
            "Equipo Sur,EXCLUDED_DAY,FRIDAY,,MONDAY;TUESDAY;WEDNESDAY,THURSDAY,18:00;19:00;20:00;21:00,22:00",
            "");

    private final TeamPreferenceCsvImportService service;

    public TeamPreferenceCsvImportController(TeamPreferenceCsvImportService service) {
        this.service = service;
    }

    @GetMapping("/template")
    public ResponseEntity<byte[]> template(@PathVariable UUID competitionId) {
        return ResponseEntity.ok()
                .contentType(MediaType.parseMediaType("text/csv;charset=UTF-8"))
                .header("Content-Disposition", "attachment; filename=team-preferences-template.csv")
                .header("Cache-Control", "no-store")
                .body(TEMPLATE.getBytes(StandardCharsets.UTF_8));
    }

    @PostMapping(value = "/preview", consumes = "text/csv")
    public TeamPreferenceCsvImportService.Preview preview(@PathVariable UUID competitionId,
            @RequestParam(defaultValue = "false") boolean replaceExisting, HttpServletRequest request)
            throws IOException {
        return service.preview(competitionId, read(request), replaceExisting);
    }

    @PostMapping(value = "/confirm", consumes = "text/csv")
    public TeamPreferenceCsvImportService.Result confirm(@PathVariable UUID competitionId,
            @RequestParam("sha256") String sha256,
            @RequestParam(defaultValue = "false") boolean replaceExisting, HttpServletRequest request)
            throws IOException {
        return service.confirm(competitionId, read(request), sha256, replaceExisting);
    }

    /** Reads at most MAX_BYTES + 1 bytes so oversized bodies are detected without buffering them fully. */
    private byte[] read(HttpServletRequest request) throws IOException {
        byte[] bytes = request.getInputStream().readNBytes(TeamPreferenceCsvImportService.MAX_BYTES + 1);
        if (bytes.length > TeamPreferenceCsvImportService.MAX_BYTES) {
            throw new IllegalArgumentException("Archivo demasiado grande");
        }
        return bytes;
    }

    @ExceptionHandler(IllegalArgumentException.class)
    public ResponseEntity<Map<String, String>> invalid(IllegalArgumentException ex) {
        return ResponseEntity.status(HttpStatus.BAD_REQUEST).body(Map.of("message", ex.getMessage()));
    }
}
