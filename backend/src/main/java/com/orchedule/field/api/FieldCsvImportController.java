package com.orchedule.field.api;

import com.orchedule.field.application.csv.FieldCsvImportService;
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
@RequestMapping("/api/v1/venues/{venueId}/fields/imports/csv")
@PreAuthorize("hasAnyRole('ADMIN','ORGANIZER')")
public class FieldCsvImportController {
    private final FieldCsvImportService service;

    public FieldCsvImportController(FieldCsvImportService service) {
        this.service = service;
    }

    @GetMapping("/template")
    public ResponseEntity<byte[]> template(@PathVariable UUID venueId) {
        return ResponseEntity.ok()
                .contentType(MediaType.parseMediaType("text/csv;charset=UTF-8"))
                .header("Content-Disposition", "attachment; filename=fields-template.csv")
                .header("Cache-Control", "no-store")
                .body("name\nCampo 1\nCampo 2\n".getBytes(StandardCharsets.UTF_8));
    }

    @PostMapping(value = "/preview", consumes = "text/csv")
    public FieldCsvImportService.Preview preview(@PathVariable UUID venueId, HttpServletRequest request)
            throws IOException {
        return service.preview(venueId, read(request));
    }

    @PostMapping(value = "/confirm", consumes = "text/csv")
    public FieldCsvImportService.Result confirm(@PathVariable UUID venueId, HttpServletRequest request,
            @RequestParam("sha256") String sha256) throws IOException {
        return service.confirm(venueId, read(request), sha256);
    }

    /** Reads at most MAX_BYTES + 1 bytes so oversized bodies are detected without buffering them fully. */
    private byte[] read(HttpServletRequest request) throws IOException {
        byte[] bytes = request.getInputStream().readNBytes(FieldCsvImportService.MAX_BYTES + 1);
        if (bytes.length > FieldCsvImportService.MAX_BYTES) {
            throw new IllegalArgumentException("Archivo demasiado grande");
        }
        return bytes;
    }

    @ExceptionHandler(IllegalArgumentException.class)
    public ResponseEntity<Map<String, String>> invalid(IllegalArgumentException ex) {
        return ResponseEntity.status(HttpStatus.BAD_REQUEST).body(Map.of("message", ex.getMessage()));
    }
}
