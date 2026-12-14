package com.orchedule.team.application.csv;

import com.orchedule.shared.csv.SingleColumnCsvReader;

import java.util.List;

/** Single-column `name` CSV reader for teams; delegates to the shared reader. */
public final class TeamCsvReader {
    public static final int MAX_BYTES = 131072;
    public static final int MAX_ROWS = 500;

    private final SingleColumnCsvReader delegate = new SingleColumnCsvReader("name", MAX_BYTES, MAX_ROWS, 1024);

    public List<String> read(byte[] bytes) {
        return delegate.read(bytes);
    }
}
