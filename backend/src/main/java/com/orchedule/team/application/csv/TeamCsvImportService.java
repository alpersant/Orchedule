package com.orchedule.team.application.csv;

import com.orchedule.team.application.CreateTeamService;
import com.orchedule.team.api.dto.CreateTeamRequest;
import com.orchedule.team.domain.TeamRepository;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.HexFormat;
import java.util.List;
import java.util.Locale;
import java.util.Set;

@Service
@PreAuthorize("hasAnyRole('ADMIN','ORGANIZER')")
public class TeamCsvImportService {
    private final TeamRepository teams;
    private final CreateTeamService create;
    private final TeamCsvReader reader = new TeamCsvReader();

    public TeamCsvImportService(TeamRepository teams, CreateTeamService create) {
        this.teams = teams;
        this.create = create;
    }

    public record Row(int line, String name, List<String> errors) {
        public Row { errors = List.copyOf(errors); }
    }
    public record Preview(String sha256, int count, boolean valid, List<Row> rows) {
        public Preview { rows = List.copyOf(rows); }
    }
    public record Result(int created) { }

    @Transactional(readOnly = true)
    public Preview preview(byte[] content) {
        List<String> names = reader.read(content);
        List<Row> rows = new ArrayList<>();
        Set<String> seen = new HashSet<>();
        for (int i = 0; i < names.size(); i++) {
            String name = names.get(i);
            List<String> errors = new ArrayList<>();
            if (name.isBlank() || name.length() > 120) errors.add("Nombre obligatorio, máximo 120 caracteres");
            if (name.codePoints().anyMatch(Character::isISOControl)) errors.add("No se permiten caracteres de control");
            if (!name.isEmpty() && "=+-@".indexOf(name.charAt(0)) >= 0) errors.add("Inicio de nombre no permitido en CSV");
            if (!seen.add(name.toLowerCase(Locale.ROOT))) errors.add("Nombre repetido en el archivo");
            if (!name.isBlank() && teams.existsByNameIgnoreCase(name)) errors.add("El equipo ya existe");
            rows.add(new Row(i + 2, name, errors));
        }
        return new Preview(hash(content), rows.size(), rows.stream().allMatch(r -> r.errors().isEmpty()), rows);
    }

    @Transactional(timeout = 30)
    public Result confirm(byte[] content, String expectedHash) {
        if (expectedHash == null || !hash(content).equals(expectedHash)) {
            throw new IllegalArgumentException("El archivo no coincide con la previsualización");
        }
        Preview preview = preview(content);
        if (!preview.valid()) throw new IllegalArgumentException("Corrige los errores y vuelve a previsualizar");
        for (Row row : preview.rows()) create.create(new CreateTeamRequest(row.name()));
        return new Result(preview.count());
    }

    private String hash(byte[] bytes) {
        try {
            return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(bytes));
        } catch (NoSuchAlgorithmException ex) {
            throw new IllegalStateException("SHA-256 no disponible", ex);
        }
    }
}
