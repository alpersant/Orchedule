package com.orchedule.team.api;

import com.orchedule.team.application.csv.TeamCsvImportService;
import com.orchedule.team.application.csv.TeamCsvReader;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.*;

import jakarta.servlet.http.HttpServletRequest;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.util.Map;

@RestController
@RequestMapping("/api/v1/teams/imports/csv")
@PreAuthorize("hasAnyRole('ADMIN','ORGANIZER')")
public class TeamCsvImportController {
    private final TeamCsvImportService service;

    public TeamCsvImportController(TeamCsvImportService service) { this.service = service; }

    @GetMapping("/template")
    public ResponseEntity<byte[]> template() {
        return ResponseEntity.ok().contentType(MediaType.parseMediaType("text/csv;charset=UTF-8"))
                .header("Content-Disposition", "attachment; filename=teams-template.csv")
                .header("Cache-Control", "no-store")
                .body("name\nEquipo Norte\nEquipo Sur\n".getBytes(StandardCharsets.UTF_8));
    }

    @PostMapping(value = "/preview", consumes = "text/csv")
    public TeamCsvImportService.Preview preview(HttpServletRequest request) throws IOException {
        return service.preview(read(request));
    }

    @PostMapping(value = "/confirm", consumes = "text/csv")
    public TeamCsvImportService.Result confirm(HttpServletRequest request,
            @RequestParam("sha256") String hash) throws IOException {
        return service.confirm(read(request), hash);
    }

    private byte[] read(HttpServletRequest request) throws IOException {
        byte[] bytes = request.getInputStream().readNBytes(TeamCsvReader.MAX_BYTES + 1);
        if (bytes.length > TeamCsvReader.MAX_BYTES) throw new IllegalArgumentException("Archivo demasiado grande");
        return bytes;
    }

    @ExceptionHandler(IllegalArgumentException.class)
    public ResponseEntity<Map<String, String>> invalid(IllegalArgumentException ex) {
        return ResponseEntity.status(HttpStatus.BAD_REQUEST).body(Map.of("message", ex.getMessage()));
    }
}
