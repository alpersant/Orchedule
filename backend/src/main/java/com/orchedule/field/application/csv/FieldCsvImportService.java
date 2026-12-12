package com.orchedule.field.application.csv;

import com.orchedule.field.application.CreateFieldService;
import com.orchedule.field.application.exception.InvalidFieldException;
import com.orchedule.field.application.port.ImportVenuePort;
import com.orchedule.field.domain.Field;
import com.orchedule.field.domain.FieldRepository;
import com.orchedule.field.domain.FieldValidator;
import com.orchedule.shared.csv.CsvNames;
import com.orchedule.shared.csv.SingleColumnCsvReader;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.ArrayList;
import java.util.HashSet;
import java.util.List;
import java.util.Locale;
import java.util.Set;
import java.util.UUID;

@Service
@PreAuthorize("hasAnyRole('ADMIN','ORGANIZER')")
public class FieldCsvImportService {
    public static final int MAX_BYTES = 131072;
    public static final int MAX_ROWS = 200;

    private final FieldRepository fields;
    private final CreateFieldService create;
    private final ImportVenuePort venues;
    private final SingleColumnCsvReader reader = new SingleColumnCsvReader("name", MAX_BYTES, MAX_ROWS, 512);

    public FieldCsvImportService(FieldRepository fields, CreateFieldService create, ImportVenuePort venues) {
        this.fields = fields;
        this.create = create;
        this.venues = venues;
    }

    public record Row(int line, String name, List<String> errors) {
        public Row {
            errors = List.copyOf(errors);
        }
    }

    public record Preview(String sha256, int count, boolean valid, List<Row> rows) {
        public Preview {
            rows = List.copyOf(rows);
        }
    }

    public record Result(int created) { }

    @Transactional(readOnly = true)
    public Preview preview(UUID venueId, byte[] content) {
        if (!venues.isActive(venueId)) {
            throw notAvailable();
        }
        return evaluate(venueId, content);
    }

    /** Locks the venue, revalidates the file and creates all fields or none. */
    @Transactional(timeout = 30)
    public Result confirm(UUID venueId, byte[] content, String expectedHash) {
        if (!CsvNames.sameHash(expectedHash, content)) {
            throw new IllegalArgumentException("El archivo no coincide con la previsualización");
        }
        // The row lock serializes concurrent imports into the same venue.
        if (!venues.lockIfActive(venueId)) {
            throw notAvailable();
        }
        Preview preview = evaluate(venueId, content);
        if (!preview.valid()) {
            throw new IllegalArgumentException("Corrige los errores y vuelve a previsualizar");
        }
        for (Row row : preview.rows()) {
            create.create(venueId, row.name());
        }
        return new Result(preview.count());
    }

    private Preview evaluate(UUID venueId, byte[] content) {
        List<String> names = reader.read(content);
        // Case-insensitive on purpose: stricter than the database unique constraint, avoids confusing names.
        Set<String> existing = new HashSet<>();
        for (Field field : fields.findByVenueId(venueId)) {
            existing.add(field.getName().toLowerCase(Locale.ROOT));
        }
        Set<String> seen = new HashSet<>();
        List<Row> rows = new ArrayList<>();
        for (int i = 0; i < names.size(); i++) {
            String name = names.get(i);
            List<String> errors = new ArrayList<>(CsvNames.safetyErrors(name));
            try {
                FieldValidator.validateName(name);
            } catch (InvalidFieldException ex) {
                errors.add("Nombre obligatorio, máximo 100 caracteres");
            }
            String key = name.toLowerCase(Locale.ROOT);
            if (!seen.add(key)) {
                errors.add("Nombre repetido en el archivo");
            }
            if (existing.contains(key)) {
                errors.add("Ya existe un campo con ese nombre en la instalación");
            }
            rows.add(new Row(i + 2, name, errors));
        }
        boolean valid = rows.stream().allMatch(r -> r.errors().isEmpty());
        return new Preview(CsvNames.sha256(content), rows.size(), valid, rows);
    }

    private IllegalArgumentException notAvailable() {
        return new IllegalArgumentException("La instalación no existe o no está activa");
    }
}
