package com.orchedule.team.application.csv;

import java.nio.ByteBuffer;
import java.nio.charset.CharacterCodingException;
import java.nio.charset.CodingErrorAction;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.List;

/** CSV UTF-8 de una columna. Admite comillas escapadas y comas dentro del nombre. */
public final class TeamCsvReader {
    public static final int MAX_BYTES = 131072;
    public static final int MAX_ROWS = 500;

    public List<String> read(byte[] bytes) {
        if (bytes.length == 0 || bytes.length > MAX_BYTES) {
            throw new IllegalArgumentException("El CSV debe ocupar entre 1 y 131072 bytes");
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
        if (!lines[0].equals("name")) {
            throw new IllegalArgumentException("La primera línea debe ser exactamente name");
        }
        int end = lines.length;
        if (end > 1 && lines[end - 1].isEmpty()) end--;
        if (end < 2 || end - 1 > MAX_ROWS) {
            throw new IllegalArgumentException("El CSV debe contener entre 1 y 500 equipos");
        }
        List<String> names = new ArrayList<>();
        for (int i = 1; i < end; i++) names.add(cell(lines[i], i + 1));
        return List.copyOf(names);
    }

    private String cell(String line, int number) {
        if (line.length() > 1024) throw invalid(number);
        if (!line.startsWith("\"")) {
            if (line.indexOf(',') >= 0 || line.indexOf('"') >= 0) throw invalid(number);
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
                + ": se admite una columna; no se permiten saltos de línea dentro de celdas");
    }
}
