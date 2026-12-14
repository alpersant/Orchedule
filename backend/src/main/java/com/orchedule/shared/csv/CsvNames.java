package com.orchedule.shared.csv;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.util.ArrayList;
import java.util.HexFormat;
import java.util.List;

/** Shared safety rules for names imported from CSV files. */
public final class CsvNames {
    private CsvNames() { }

    /** Generic name errors; module-specific rules are added by the callers. */
    public static List<String> safetyErrors(String name) {
        List<String> errors = new ArrayList<>();
        if (name.codePoints().anyMatch(Character::isISOControl)) {
            errors.add("No se permiten caracteres de control");
        }
        // Leading formula characters would be executed if the file is opened in a spreadsheet.
        if (!name.isEmpty() && "=+-@".indexOf(name.charAt(0)) >= 0) {
            errors.add("Inicio de nombre no permitido en CSV");
        }
        return errors;
    }

    public static String sha256(byte[] bytes) {
        try {
            return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(bytes));
        } catch (NoSuchAlgorithmException ex) {
            throw new IllegalStateException("SHA-256 no disponible", ex);
        }
    }

    /** Constant-time comparison of the expected hash with the hash of the given content. */
    public static boolean sameHash(String expected, byte[] bytes) {
        return expected != null && MessageDigest.isEqual(
                expected.getBytes(StandardCharsets.UTF_8), sha256(bytes).getBytes(StandardCharsets.UTF_8));
    }
}
