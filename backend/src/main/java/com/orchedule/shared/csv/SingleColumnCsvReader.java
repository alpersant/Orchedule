package com.orchedule.shared.csv;

import java.nio.ByteBuffer;
import java.nio.charset.CharacterCodingException;
import java.nio.charset.CodingErrorAction;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.List;

/**
 * Strict single-column UTF-8 CSV reader.
 * Supports an optional BOM, double quotes and escaped quotes. Line breaks inside cells are rejected.
 */
public final class SingleColumnCsvReader {
    private final String header;
    private final int maxBytes;
    private final int maxRows;
    private final int maxLineLength;

    public SingleColumnCsvReader(String header, int maxBytes, int maxRows, int maxLineLength) {
        if (header == null || header.isBlank() || maxBytes < 1 || maxRows < 1 || maxLineLength < 1) {
            throw new IllegalArgumentException("Configuración de lector CSV inválida");
        }
        this.header = header;
        this.maxBytes = maxBytes;
        this.maxRows = maxRows;
        this.maxLineLength = maxLineLength;
    }

    public List<String> read(byte[] bytes) {
        if (bytes == null || bytes.length == 0 || bytes.length > maxBytes) {
            throw new IllegalArgumentException("El CSV debe ocupar entre 1 y " + maxBytes + " bytes");
        }
        final String text;
        try {
            text = StandardCharsets.UTF_8.newDecoder()
                    .onMalformedInput(CodingErrorAction.REPORT)
                    .onUnmappableCharacter(CodingErrorAction.REPORT)
                    .decode(ByteBuffer.wrap(bytes)).toString();
        } catch (CharacterCodingException ex) {
            throw new IllegalArgumentException("El archivo debe estar codificado en UTF-8");
        }
        String normalized = text.startsWith("\uFEFF") ? text.substring(1) : text;
        String[] lines = normalized.split("\r\n|\n|\r", -1);
        if (!lines[0].equals(header)) {
            throw new IllegalArgumentException("La primera línea debe ser exactamente " + header);
        }
        int end = lines.length;
        // A single trailing line break produces one empty last element; ignore only that one.
        if (end > 1 && lines[end - 1].isEmpty()) {
            end--;
        }
        if (end < 2 || end - 1 > maxRows) {
            throw new IllegalArgumentException("El CSV debe contener entre 1 y " + maxRows + " filas");
        }
        List<String> values = new ArrayList<>();
        for (int i = 1; i < end; i++) {
            values.add(cell(lines[i], i + 1));
        }
        return List.copyOf(values);
    }

    private String cell(String line, int number) {
        if (line.length() > maxLineLength) {
            throw invalid(number);
        }
        if (!line.startsWith("\"")) {
            if (line.indexOf(',') >= 0 || line.indexOf('"') >= 0) {
                throw invalid(number);
            }
            return line.trim();
        }
        StringBuilder value = new StringBuilder();
        for (int i = 1; i < line.length(); i++) {
            char c = line.charAt(i);
            if (c != '"') {
                value.append(c);
            } else if (i + 1 < line.length() && line.charAt(i + 1) == '"') {
                value.append('"');
                i++;
            } else if (i == line.length() - 1) {
                return value.toString().trim();
            } else {
                throw invalid(number);
            }
        }
        throw invalid(number);
    }

    private IllegalArgumentException invalid(int line) {
        return new IllegalArgumentException("CSV inválido en la línea " + line
                + ": se admite una columna y no se permiten saltos de línea dentro de celdas");
    }
}
