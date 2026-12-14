package com.orchedule.shared.csv;

import java.util.ArrayList;
import java.util.List;

/** Strict single-column UTF-8 CSV reader; a thin wrapper over {@link CsvTableReader}. */
public final class SingleColumnCsvReader {
    private final CsvTableReader delegate;

    public SingleColumnCsvReader(String header, int maxBytes, int maxRows, int maxLineLength) {
        if (header == null || header.isBlank()) {
            throw new IllegalArgumentException("Configuración de lector CSV inválida");
        }
        this.delegate = new CsvTableReader(List.of(header), maxBytes, maxRows, maxLineLength);
    }

    public List<String> read(byte[] bytes) {
        List<String> values = new ArrayList<>();
        for (List<String> row : delegate.read(bytes)) {
            values.add(row.getFirst());
        }
        return List.copyOf(values);
    }
}
