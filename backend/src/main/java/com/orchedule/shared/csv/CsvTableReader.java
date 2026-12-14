package com.orchedule.shared.csv;

import java.nio.ByteBuffer;
import java.nio.charset.CharacterCodingException;
import java.nio.charset.CodingErrorAction;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.List;

/**
 * Strict UTF-8 CSV reader for tables with a fixed header.
 * Supports an optional BOM, double quotes and escaped quotes. Line breaks inside cells are rejected.
 * Every row must have exactly as many cells as the header.
 */
public final class CsvTableReader {
    private final List<String> columns;
    private final int maxBytes;
    private final int maxRows;
    private final int maxLineLength;

    public CsvTableReader(List<String> columns, int maxBytes, int maxRows, int maxLineLength) {
        if (columns == null || columns.isEmpty() || maxBytes < 1 || maxRows < 1 || maxLineLength < 1) {
            throw new IllegalArgumentException("Configuración de lector CSV inválida");
        }
        this.columns = List.copyOf(columns);
        this.maxBytes = maxBytes;
        this.maxRows = maxRows;
        this.maxLineLength = maxLineLength;
    }

    /** Returns the data rows; the header is validated and not included. */
    public List<List<String>> read(byte[] bytes) {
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
        if (!lines[0].equals(String.join(",", columns))) {
            throw new IllegalArgumentException(
                    "La primera línea debe ser exactamente " + String.join(",", columns));
        }
        int end = lines.length;
        // A single trailing line break produces one empty last element; ignore only that one.
        if (end > 1 && lines[end - 1].isEmpty()) {
            end--;
        }
        if (end < 2 || end - 1 > maxRows) {
            throw new IllegalArgumentException("El CSV debe contener entre 1 y " + maxRows + " filas");
        }
        List<List<String>> rows = new ArrayList<>();
        for (int i = 1; i < end; i++) {
            List<String> cells = parse(lines[i], i + 1);
            if (cells.size() != columns.size()) {
                throw invalid(i + 1);
            }
            rows.add(List.copyOf(cells));
        }
        return List.copyOf(rows);
    }

    private List<String> parse(String line, int number) {
        if (line.length() > maxLineLength) {
            throw invalid(number);
        }
        List<String> cells = new ArrayList<>();
        int n = line.length();
        int i = 0;
        while (true) {
            StringBuilder cell = new StringBuilder();
            if (i < n && line.charAt(i) == '"') {
                i++;
                boolean closed = false;
                while (i < n) {
                    char c = line.charAt(i);
                    if (c != '"') {
                        cell.append(c);
                        i++;
                    } else if (i + 1 < n && line.charAt(i + 1) == '"') {
                        cell.append('"');
                        i += 2;
                    } else {
                        closed = true;
                        i++;
                        break;
                    }
                }
                // After the closing quote only a separator or the end of the line is allowed.
                if (!closed || (i < n && line.charAt(i) != ',')) {
                    throw invalid(number);
                }
            } else {
                while (i < n && line.charAt(i) != ',') {
                    char c = line.charAt(i);
                    if (c == '"') {
                        throw invalid(number);
                    }
                    cell.append(c);
                    i++;
                }
            }
            cells.add(cell.toString().trim());
            if (i >= n) {
                return cells;
            }
            i++; // skip the separator
        }
    }

    private IllegalArgumentException invalid(int line) {
        return new IllegalArgumentException("CSV inválido en la línea " + line
                + ": revisa el número de columnas, las comillas y que no haya saltos de línea dentro de celdas");
    }
}
